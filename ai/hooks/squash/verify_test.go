package squash

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestVerifyCandidate(t *testing.T) {
	f := fixture(t)
	r := prepareVerifyTestRun(t, f)
	tip := setVerifyTestTip(t, r, f.B)
	if got, err := verifyCandidate(r); err != nil || got != tip {
		t.Fatalf("verifyCandidate = %q, %v; want %s", got, err, tip)
	}
}

func TestVerifyCandidateWithNoSurvivingChanges(t *testing.T) {
	f := fixture(t)
	testGit(t, f.Dir, "restore", "--source="+f.B, "--worktree", "--staged", "--", "file.txt")
	testGit(t, f.Dir, "commit", "-m", "Restore the base tree")
	r := prepareVerifyTestRun(t, f)
	if got, err := verifyCandidate(r); err != nil || got != f.B {
		t.Fatalf("verifyCandidate = %q, %v; want base %s", got, err, f.B)
	}
}

func TestVerifyCandidateRejectsInvalidHistory(t *testing.T) {
	t.Run("wrong base with matching tree", func(t *testing.T) {
		f := fixture(t)
		r := prepareVerifyTestRun(t, f)
		tip := setVerifyTestTip(t, r, f.A)
		requireVerifyError(t, r, "does not descend from base", tip, f.B)
	})
	t.Run("merge with matching tree", func(t *testing.T) {
		f := fixture(t)
		r := prepareVerifyTestRun(t, f)
		merge := setVerifyTestTip(t, r, f.B, f.C)
		requireVerifyError(t, r, "contains merge commit", merge)
	})
}

func TestVerifyCandidateRejectsTreeMismatch(t *testing.T) {
	t.Setenv("LC_ALL", "C")
	for _, tc := range []struct {
		name   string
		change func(*testing.T, string)
		want   string
	}{
		{
			name: "content",
			change: func(t *testing.T, path string) {
				if err := os.WriteFile(path, []byte("wrong contents\n"), 0644); err != nil {
					t.Fatal(err)
				}
			},
			want: "1 insertion(+), 1 deletion(-)",
		},
		{
			name: "mode",
			change: func(t *testing.T, path string) {
				if err := os.Chmod(path, 0755); err != nil {
					t.Fatal(err)
				}
			},
			want: "mode change 100644 => 100755 file.txt",
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			f := fixture(t)
			r := prepareVerifyTestRun(t, f)
			setVerifyTestTip(t, r, f.B)
			tc.change(t, filepath.Join(r.Worktree, "file.txt"))
			testGit(t, r.Worktree, "add", "--", "file.txt")
			testGit(t, r.Worktree, "commit", "-m", "Change candidate tree")
			requireVerifyError(t, r, "differs from original tree", "file.txt", tc.want)
		})
	}
}

func TestVerifyCandidateRejectsInvalidWorktree(t *testing.T) {
	f := fixture(t)
	r := prepareVerifyTestRun(t, f)
	setVerifyTestTip(t, r, f.B)
	file := filepath.Join(r.Worktree, "file.txt")
	if err := os.WriteFile(file, []byte("uncommitted\n"), 0644); err != nil {
		t.Fatal(err)
	}
	requireVerifyError(t, r, "candidate worktree", "changes")
	testGit(t, r.Worktree, "restore", "--", "file.txt")
	testGit(t, r.Worktree, "switch", "-c", "candidate-branch")
	requireVerifyError(t, r, "expected detached candidate HEAD", "refs/heads/candidate-branch")
	testGit(t, r.Worktree, "switch", "--detach")

	subdir := r
	subdir.Worktree = filepath.Join(r.Worktree, "nested")
	if err := os.Mkdir(subdir.Worktree, 0755); err != nil {
		t.Fatal(err)
	}
	requireVerifyError(t, subdir, "inside Git worktree")

	foreign := r
	foreign.Worktree = filepath.Join(t.TempDir(), "foreign")
	testGit(t, f.Dir, "clone", "--", f.Dir, foreign.Worktree)
	testGit(t, foreign.Worktree, "switch", "--detach", r.Head)
	requireVerifyError(t, foreign, "belongs to a different Git repository")

	unregistered := r
	unregistered.Worktree = t.TempDir()
	gitFile, err := os.ReadFile(filepath.Join(r.Worktree, ".git"))
	if err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(unregistered.Worktree, ".git"), gitFile, 0644); err != nil {
		t.Fatal(err)
	}
	requireVerifyError(t, unregistered, "is unregistered")

	original := r
	original.Worktree = r.Root
	requireVerifyError(t, original, "must be a separate linked worktree")
}

func prepareVerifyTestRun(t *testing.T, f Fixture) Run {
	t.Helper()
	s, err := capture(f.Dir, "main")
	if err != nil {
		t.Fatal(err)
	}
	r := Run{
		Snapshot: s,
		Base:     f.B,
		Backup:   "backup/test-candidate",
		Worktree: filepath.Join(t.TempDir(), "candidate copy"),
	}
	testGit(t, f.Dir, "branch", r.Backup, r.Head)
	testGit(t, f.Dir, "worktree", "add", "--detach", r.Worktree, r.Base)
	t.Cleanup(func() {
		for _, branch := range []string{r.Branch, r.Backup} {
			if got := testGit(t, r.Root, "rev-parse", "refs/heads/"+branch); got != r.Head {
				t.Errorf("branch %s = %s after verification, want %s", branch, got, r.Head)
			}
		}
	})
	return r
}

func setVerifyTestTip(t *testing.T, r Run, parents ...string) string {
	t.Helper()
	args := []string{"commit-tree", r.Tree, "-m", "Reorganized changes"}
	for _, parent := range parents {
		args = append(args, "-p", parent)
	}
	tip := testGit(t, r.Worktree, args...)
	testGit(t, r.Worktree, "switch", "--detach", tip)
	return tip
}

func requireVerifyError(t *testing.T, r Run, parts ...string) {
	t.Helper()
	got, err := verifyCandidate(r)
	if err == nil || got != "" {
		t.Fatalf("verifyCandidate = %q, %v; want a rejected candidate", got, err)
	}
	for _, part := range parts {
		if !strings.Contains(err.Error(), part) {
			t.Errorf("verification error %q does not contain %q", err, part)
		}
	}
}

func TestVerifyCandidateRejectsHiddenEdit(t *testing.T) {
	f := fixture(t)
	r := prepareVerifyTestRun(t, f)
	setVerifyTestTip(t, r, f.B)
	testGit(t, r.Worktree, "update-index", "--assume-unchanged", "file.txt")
	if err := os.WriteFile(filepath.Join(r.Worktree, "file.txt"), []byte("unsaved change"), 0644); err != nil {
		t.Fatal(err)
	}
	requireVerifyError(t, r, "candidate worktree", "changes")
}
