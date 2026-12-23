// Package squash validates squash invocations and guards local Git rewrites.
package squash

// Options are the arguments of a squash invocation, before resolving revisions.
type Options struct {
	Base           string `json:"base"`
	Head           string `json:"head"`
	Branch         string `json:"branch"`
	AllowPublished bool   `json:"allowpublished"`
	Hint           string `json:"hint"`
}

// Snapshot identifies the original checkout by absolute paths, short branch
// name and full commit and tree IDs.
type Snapshot struct {
	Root   string `json:"root"`
	GitDir string `json:"gitdir"`
	Branch string `json:"branch"`
	Head   string `json:"head"`
	Tree   string `json:"tree"`
}

// Run pins the base at validation. Begin fills in the backup branch name
// and the path of the detached worktree used to construct the replacement.
type Run struct {
	Snapshot
	ID       string `json:"id"`
	Base     string `json:"base"`
	Backup   string `json:"backup"`
	Worktree string `json:"worktree"`
}
