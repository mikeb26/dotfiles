package squash

import (
	"bytes"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

func capture(dir, branch string) (Snapshot, error) {
	root, err := git(dir, "rev-parse", "--show-toplevel")
	if err != nil {
		return Snapshot{}, fmt.Errorf("expected a Git worktree at %q: %w", dir, err)
	}
	gitDir, err := git(root, "rev-parse", "--absolute-git-dir")
	if err != nil {
		return Snapshot{}, fmt.Errorf("find Git directory for %q: %w", root, err)
	}
	if err := checkOperations(root, gitDir); err != nil {
		return Snapshot{}, err
	}

	ref, err := git(root, "symbolic-ref", "--quiet", "--no-recurse", "HEAD")
	if err != nil {
		var exit *exec.ExitError
		if errors.As(err, &exit) && exit.ExitCode() == 1 {
			return Snapshot{}, fmt.Errorf("expected branch %q, found detached HEAD", branch)
		}
		return Snapshot{}, fmt.Errorf("check expected branch %q: %w", branch, err)
	}
	if ref != "refs/heads/"+branch {
		return Snapshot{}, fmt.Errorf("expected branch %q, found HEAD pointing to %q", branch, ref)
	}
	if err := checkClean(root); err != nil {
		return Snapshot{}, err
	}

	head, err := git(root, "rev-parse", "--verify", "HEAD^{commit}")
	if err != nil {
		return Snapshot{}, fmt.Errorf("resolve HEAD commit: %w", err)
	}
	tree, err := git(root, "rev-parse", "--verify", head+"^{tree}")
	if err != nil {
		return Snapshot{}, fmt.Errorf("resolve HEAD tree: %w", err)
	}
	return Snapshot{Root: root, GitDir: gitDir, Branch: branch, Head: head, Tree: tree}, nil
}

func checkOperations(root, gitDir string) error {
	for _, marker := range []string{"rebase-merge", "rebase-apply"} {
		_, err := os.Lstat(filepath.Join(gitDir, marker))
		if err == nil {
			return errors.New("rebase in progress")
		}
		if !errors.Is(err, os.ErrNotExist) {
			return fmt.Errorf("check Git operation state: %w", err)
		}
	}
	for _, state := range []struct {
		ref       string
		operation string
	}{
		{"MERGE_HEAD", "merge"},
		{"CHERRY_PICK_HEAD", "cherry-pick"},
	} {
		// Look up the exact ref through Git so worktree-local refs are found
		// on every backend, without matching a branch of the same name.
		_, err := git(root, "show-ref", "--exists", state.ref)
		if err == nil {
			return fmt.Errorf("%s in progress", state.operation)
		}
		var exit *exec.ExitError
		if !errors.As(err, &exit) || exit.ExitCode() != 2 {
			return fmt.Errorf("check %s: %w", state.ref, err)
		}
	}
	// A multi-commit cherry-pick can pause between picks without a
	// CHERRY_PICK_HEAD, for example when a commit hook fails.
	todo, err := os.ReadFile(filepath.Join(gitDir, "sequencer", "todo"))
	if err != nil && !errors.Is(err, os.ErrNotExist) {
		return fmt.Errorf("check Git sequencer: %w", err)
	}
	if bytes.HasPrefix(bytes.TrimSpace(todo), []byte("pick ")) {
		return errors.New("cherry-pick in progress")
	}
	return nil
}

func checkClean(dir string) error {
	status, err := git(dir, "-c", "core.fsmonitor=false", "status", "--porcelain=v1", "--no-branch", "--untracked-files=all", "--ignore-submodules=none")
	if err != nil {
		return fmt.Errorf("check worktree status: %w", err)
	}
	if status != "" {
		return errors.New("worktree has staged, unstaged, or untracked changes")
	}
	return checkHiddenEdits(dir)
}

// Git status trusts assume-unchanged and skip-worktree entries. Recheck
// those files against their indexed blobs in a scratch index without the
// flags. This leaves the real index untouched, even on rejection.
func checkHiddenEdits(dir string) error {
	files, err := git(dir, "ls-files", "--sparse", "-v", "--stage", "-z")
	if err != nil {
		return fmt.Errorf("inspect index flags: %w", err)
	}
	var entries strings.Builder
	for files != "" {
		var entry string
		entry, files, _ = strings.Cut(files, "\x00")
		switch entry[0] {
		case 'h': // assume-unchanged
		case 'S', 's': // skip-worktree, possibly also assume-unchanged
			_, path, _ := strings.Cut(entry, "\t")
			// Absent sparse paths and collapsed sparse directories are normal.
			if strings.HasSuffix(path, "/") {
				continue
			}
			if _, err := os.Lstat(filepath.Join(dir, path)); errors.Is(err, os.ErrNotExist) {
				continue
			} else if err != nil {
				return err
			}
		default:
			continue
		}
		// The rest of --stage is already in update-index --index-info format.
		entries.WriteString(entry[2:])
		entries.WriteByte(0)
	}
	if entries.Len() == 0 {
		return nil
	}
	tempDir, err := filepath.Abs(os.TempDir())
	if err != nil {
		return err
	}
	tmp, err := os.MkdirTemp(tempDir, "dotfiles-squash-index-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(tmp)
	index := "GIT_INDEX_FILE=" + filepath.Join(tmp, "index")
	load := gitCommand(dir, "-c", "core.splitIndex=false", "-c", "core.hooksPath=/dev/null",
		"-c", "core.ignoreStat=false", "update-index", "-z", "--index-info")
	load.Env = append(load.Env, index)
	load.Stdin = strings.NewReader(entries.String())
	if err := load.Run(); err != nil {
		return fmt.Errorf("prepare temporary index: %w", err)
	}
	diff := gitCommand(dir, "-c", "core.fsmonitor=false", "diff", "--quiet", "--no-ext-diff",
		"--no-textconv", "--ignore-submodules=none", "--")
	diff.Env = append(diff.Env, index)
	if err := diff.Run(); err != nil {
		if gitExitOne(err) {
			return errors.New("worktree has changes hidden by assume-unchanged or skip-worktree")
		}
		return fmt.Errorf("check files with index flags: %w", err)
	}
	return nil
}
