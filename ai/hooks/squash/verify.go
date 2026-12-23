package squash

import (
	"fmt"
	"path/filepath"
	"slices"
	"strings"
)

func verifyCandidate(r Run) (string, error) {
	if err := checkCandidateWorktree(r); err != nil {
		return "", err
	}
	tip, err := git(r.Worktree, "rev-parse", "--verify", "HEAD^{commit}")
	if err != nil {
		return "", fmt.Errorf("read candidate HEAD: %w", err)
	}
	if _, err := git(r.Worktree, "merge-base", "--is-ancestor", r.Base, tip); err != nil {
		if gitExitOne(err) {
			return "", fmt.Errorf("candidate %s does not descend from base %s", tip, r.Base)
		}
		return "", fmt.Errorf("check candidate ancestry: %w", err)
	}
	merge, err := git(r.Worktree, "rev-list", "--merges", "--max-count=1", r.Base+".."+tip, "--")
	if err != nil {
		return "", fmt.Errorf("inspect replacement history: %w", err)
	}
	if merge != "" {
		return "", fmt.Errorf("replacement history contains merge commit %s", merge)
	}
	tree, err := git(r.Worktree, "rev-parse", "--verify", tip+"^{tree}")
	if err != nil {
		return "", fmt.Errorf("resolve candidate tree: %w", err)
	}
	if tree != r.Tree {
		diff, err := git(r.Worktree, "diff", "--no-ext-diff", "--no-textconv", "--summary", "--stat", "--ignore-submodules=none", r.Head, tip, "--")
		if err != nil {
			return "", fmt.Errorf("candidate tree %s differs from original tree %s (git diff failed: %w)", tree, r.Tree, err)
		}
		return "", fmt.Errorf("candidate tree %s differs from original tree %s:\n%s", tree, r.Tree, diff)
	}
	return tip, nil
}

func checkCandidateWorktree(r Run) error {
	path, err := filepath.EvalSymlinks(r.Worktree)
	if err != nil {
		return fmt.Errorf("resolve candidate worktree %q: %w", r.Worktree, err)
	}
	root, err := git(r.Worktree, "rev-parse", "--show-toplevel")
	if err != nil {
		return fmt.Errorf("find candidate worktree root: %w", err)
	}
	if root != path {
		return fmt.Errorf("candidate path %q is inside Git worktree %q", path, root)
	}
	originalGitDir, err := git(r.Root, "rev-parse", "--path-format=absolute", "--git-common-dir")
	if err != nil {
		return fmt.Errorf("find original repository: %w", err)
	}
	common, err := git(root, "rev-parse", "--path-format=absolute", "--git-common-dir")
	if err != nil {
		return fmt.Errorf("find candidate repository: %w", err)
	}
	if common != originalGitDir {
		return fmt.Errorf("candidate worktree %q belongs to a different Git repository", root)
	}
	gitDir, err := git(root, "rev-parse", "--absolute-git-dir")
	if err != nil {
		return fmt.Errorf("find candidate Git directory: %w", err)
	}
	if gitDir == r.GitDir || gitDir == common {
		return fmt.Errorf("candidate path %q must be a separate linked worktree", root)
	}
	worktrees, err := git(r.Root, "worktree", "list", "--porcelain", "-z")
	if err != nil {
		return fmt.Errorf("list registered worktrees: %w", err)
	}
	if !slices.Contains(strings.Split(worktrees, "\x00"), "worktree "+root) {
		return fmt.Errorf("candidate worktree %q is unregistered", root)
	}
	if err := checkOperations(root, gitDir); err != nil {
		return fmt.Errorf("candidate worktree: %w", err)
	}
	ref, err := git(root, "symbolic-ref", "--quiet", "--no-recurse", "HEAD")
	if err == nil {
		return fmt.Errorf("expected detached candidate HEAD, found %q", ref)
	}
	if !gitExitOne(err) {
		return fmt.Errorf("check that candidate HEAD is detached: %w", err)
	}
	if err := checkClean(root); err != nil {
		return fmt.Errorf("candidate worktree: %w", err)
	}
	return nil
}
