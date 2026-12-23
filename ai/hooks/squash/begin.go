package squash

import (
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
)

// Begin creates the recovery branch and detached worktree for a validated run.
func Begin(cwd, id string) (Run, error) {
	r, err := loadRun(cwd, id)
	if err != nil {
		return Run{}, err
	}
	if r.Backup != "" {
		return Run{}, fmt.Errorf("squash run %q already began with backup %s and worktree %q", id, r.Backup, r.Worktree)
	}
	tempDir, err := isolatedTempDir(r.Root)
	if err != nil {
		return Run{}, err
	}
	if err := recheckCheckout(r, r.Head); err != nil {
		return Run{}, err
	}
	r.Backup = "backup/squash-" + id
	if err := createRunBackup(r); err != nil {
		return Run{}, fmt.Errorf("create squash backup %s: %w", r.Backup, err)
	}

	r.Worktree, err = os.MkdirTemp(tempDir, "dotfiles-squash-")
	if err != nil {
		return Run{}, fmt.Errorf("create temporary directory, backup %s retained: %w", r.Backup, err)
	}
	if _, err := git(r.Root, "worktree", "add", "--detach", "--", r.Worktree, r.Base); err != nil {
		if removeErr := os.Remove(r.Worktree); removeErr != nil && !errors.Is(removeErr, os.ErrNotExist) {
			err = errors.Join(err, removeErr)
		}
		return Run{}, fmt.Errorf("create detached worktree %q, backup %s retained: %w", r.Worktree, r.Backup, err)
	}
	if err := checkInitialCandidate(r); err != nil {
		return Run{}, fmt.Errorf("verify candidate checkout, backup %s and worktree %q retained: %w", r.Backup, r.Worktree, err)
	}
	if err := saveRun(r); err != nil {
		return Run{}, fmt.Errorf("record prepared run, backup %s and worktree %q retained: %w", r.Backup, r.Worktree, err)
	}
	return r, nil
}

func isolatedTempDir(root string) (string, error) {
	// Resolve symlinks before Abs cleans away any following "..".
	path, err := filepath.EvalSymlinks(os.TempDir())
	if err != nil {
		return "", fmt.Errorf("resolve temporary directory: %w", err)
	}
	tempDir, err := filepath.Abs(path)
	if err != nil {
		return "", fmt.Errorf("locate temporary directory %q: %w", path, err)
	}
	checkout, err := os.Stat(root)
	if err != nil {
		return "", fmt.Errorf("inspect original checkout %q: %w", root, err)
	}
	for dir := tempDir; ; dir = filepath.Dir(dir) {
		info, err := os.Stat(dir)
		if err != nil {
			return "", fmt.Errorf("inspect temporary directory ancestor %q: %w", dir, err)
		}
		if os.SameFile(info, checkout) {
			return "", fmt.Errorf("temporary directory %q is inside the original checkout %q", tempDir, root)
		}
		if dir == filepath.Dir(dir) {
			return tempDir, nil
		}
	}
}

func checkInitialCandidate(r Run) error {
	head, err := git(r.Worktree, "rev-parse", "--verify", "HEAD^{commit}")
	if err != nil {
		return fmt.Errorf("read candidate HEAD: %w", err)
	}
	if head != r.Base {
		return fmt.Errorf("expected candidate HEAD %s, found %s", r.Base, head)
	}
	return checkCandidateWorktree(r)
}

func recheckCheckout(r Run, expected string) error {
	current, err := capture(r.Root, r.Branch)
	if err != nil {
		return fmt.Errorf("recheck original worktree: %w", err)
	}
	if current.Root != r.Root || current.GitDir != r.GitDir {
		return fmt.Errorf("original worktree changed: expected %q (Git directory %q), found %q (Git directory %q)",
			r.Root, r.GitDir, current.Root, current.GitDir)
	}
	if current.Head != expected || current.Tree != r.Tree {
		return fmt.Errorf("original checkout changed: expected HEAD %s and tree %s, found HEAD %s and tree %s",
			expected, r.Tree, current.Head, current.Tree)
	}
	return nil
}

func createRunBackup(r Run) error {
	ref := "refs/heads/" + r.Backup
	edit := fmt.Sprintf("create %s\x00%s\x00", ref, r.Head)
	return refTransaction(r.Root, edit, func() error {
		// Git can satisfy create with a dangling symbolic ref. Check for
		// an existing ref while the transaction holds its lock.
		_, err := git(r.Root, "show-ref", "--exists", ref)
		if err == nil {
			return fmt.Errorf("ref %s already exists", ref)
		}
		var exit *exec.ExitError
		if errors.As(err, &exit) && exit.ExitCode() == 2 {
			return nil
		}
		return fmt.Errorf("check ref %s: %w", ref, err)
	})
}
