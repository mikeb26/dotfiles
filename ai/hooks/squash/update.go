package squash

import (
	"bufio"
	"bytes"
	"fmt"
	"strings"
)

// updateTarget locks both refs before inspecting HEAD. A symref-verify
// of HEAD in this transaction would also lock its referent a second time.
func updateTarget(r Run, tip string) error {
	target := "refs/heads/" + r.Branch
	backup := "refs/heads/" + r.Backup
	edits := fmt.Sprintf("verify %s\x00%s\x00update %s\x00%s\x00%s\x00", backup, r.Head, target, tip, r.Head)
	return refTransaction(r.Root, edits, func() error {
		return checkLockedRefs(r.Root, target, backup)
	})
}

// refTransaction prepares NUL-delimited update-ref operations and runs
// check under their locks. A failed check aborts the whole transaction.
func refTransaction(dir, edits string, check func() error) error {
	cmd := gitCommand(dir, "update-ref", "--no-deref", "--stdin", "-z")
	input, err := cmd.StdinPipe()
	if err != nil {
		return err
	}
	output, err := cmd.StdoutPipe()
	if err != nil {
		input.Close()
		return err
	}
	var diagnostics bytes.Buffer
	cmd.Stderr = &diagnostics
	if err := cmd.Start(); err != nil {
		return err
	}

	// NUL delimiters keep all names and object IDs literal. Closing stdin
	// before commit also aborts the transaction on any protocol error.
	reader := bufio.NewReader(output)
	acknowledge := func(phase string) error {
		response, err := reader.ReadString('\n')
		if err != nil {
			return fmt.Errorf("waiting for Git to %s: %w", phase, err)
		}
		if response != phase+": ok\n" {
			return fmt.Errorf("unexpected %s response %q", phase, response)
		}
		return nil
	}
	_, err = input.Write([]byte("start\x00" + edits + "prepare\x00"))
	if err == nil {
		err = acknowledge("start")
	}
	if err == nil {
		err = acknowledge("prepare")
	}
	if err == nil {
		checkErr := check()
		end := "commit"
		if checkErr != nil {
			end = "abort"
		}
		if _, err = input.Write([]byte(end + "\x00")); err == nil {
			err = acknowledge(end)
		}
		if err == nil {
			err = checkErr
		}
	}
	input.Close()
	if waitErr := cmd.Wait(); waitErr != nil {
		return fmt.Errorf("git update-ref: %s: %w", strings.TrimSpace(diagnostics.String()), waitErr)
	}
	return err
}

func checkLockedRefs(dir, target, backup string) error {
	// Even with --no-deref, an old-ID check can accept a symbolic ref
	// pointing at the expected commit. In particular, a backup that points
	// to the target would move along with it.
	for _, ref := range []string{target, backup} {
		to, err := git(dir, "symbolic-ref", "--quiet", "--no-recurse", ref)
		if err == nil {
			return fmt.Errorf("expected a direct ref at %s, found a link to %s", ref, to)
		}
		if !gitExitOne(err) {
			return fmt.Errorf("check %s: %w", ref, err)
		}
	}
	current, err := git(dir, "symbolic-ref", "--quiet", "--no-recurse", "HEAD")
	if gitExitOne(err) {
		return fmt.Errorf("expected HEAD on %s, found detached HEAD", target)
	}
	if err != nil {
		return fmt.Errorf("check symbolic HEAD: %w", err)
	}
	if current != target {
		return fmt.Errorf("expected HEAD on %s, found %s", target, current)
	}
	return nil
}
