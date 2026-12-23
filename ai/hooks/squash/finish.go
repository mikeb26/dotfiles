package squash

import (
	"fmt"
	"slices"
	"strings"
)

// Finish verifies the replacement before moving the original branch, then
// checks the updated checkout before discarding any recovery state.
func Finish(cwd, id string) (string, error) {
	r, err := loadRun(cwd, id)
	if err != nil {
		return "", err
	}
	if r.Worktree == "" || r.Backup == "" {
		return "", fmt.Errorf("squash run %s has not been prepared by begin", id)
	}
	recovery := fmt.Sprintf("original %s, backup %s, candidate %s", r.Head, r.Backup, r.Worktree)
	if err := recheckCheckout(r, r.Head); err != nil {
		return "", fmt.Errorf("original checkout changed (%s): %w", recovery, err)
	}
	tip, err := verifyCandidate(r)
	if err != nil {
		return "", fmt.Errorf("candidate verification failed (%s): %w", recovery, err)
	}
	if err := updateTarget(r, tip); err != nil {
		return "", fmt.Errorf("update of %s failed (%s): %w", r.Branch, recovery, err)
	}
	if err := recheckCheckout(r, tip); err != nil {
		return "", fmt.Errorf("updated %s to %s but final verification failed (%s): %w", r.Branch, tip, recovery, err)
	}
	if err := cleanUpRun(r, tip); err != nil {
		return "", fmt.Errorf("updated %s to %s but cleanup failed (original %s, backup %s): %w",
			r.Branch, tip, r.Head, r.Backup, err)
	}
	return tip, nil
}

func cleanUpRun(r Run, tip string) error {
	// A checkout or a new commit in the candidate after verification
	// must not be discarded just because the worktree is now clean.
	if err := checkCandidateWorktree(r); err != nil {
		return fmt.Errorf("retain candidate %s: %w", r.Worktree, err)
	}
	current, err := git(r.Worktree, "rev-parse", "--verify", "HEAD")
	if err != nil {
		return fmt.Errorf("read candidate %s: %w", r.Worktree, err)
	}
	if current != tip {
		return fmt.Errorf("candidate %s moved from %s to %s", r.Worktree, tip, current)
	}
	if _, err := git(r.Root, "worktree", "remove", "--", r.Worktree); err != nil {
		return fmt.Errorf("remove candidate %s: %w", r.Worktree, err)
	}

	// Delete the backup last, conditional on its original ID. A cleanup
	// failure must leave the old tip available for recovery.
	target := "refs/heads/" + r.Branch
	backup := "refs/heads/" + r.Backup
	edits := fmt.Sprintf("verify %s\x00%s\x00delete %s\x00%s\x00", target, tip, backup, r.Head)
	return refTransaction(r.Root, edits, func() error {
		if err := checkLockedRefs(r.Root, target, backup); err != nil {
			return err
		}
		worktrees, err := git(r.Root, "worktree", "list", "--porcelain", "-z")
		if err != nil {
			return fmt.Errorf("check backup usage: %w", err)
		}
		if slices.Contains(strings.Split(worktrees, "\x00"), "branch "+backup) {
			return fmt.Errorf("backup %s is now checked out", r.Backup)
		}
		return removeRun(r)
	})
}
