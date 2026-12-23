package squash

import (
	"errors"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

// Prepare a run without Begin so these tests exercise Finish in isolation.
func preparedFinishRun(t *testing.T) (Run, string) {
	t.Helper()
	f := fixture(t)
	s, err := capture(f.Dir, "main")
	if err != nil {
		t.Fatal(err)
	}
	r, err := newRun(s, f.B)
	if err != nil {
		t.Fatal(err)
	}
	r.Backup = "backup/squash-" + r.ID
	r.Worktree = filepath.Join(t.TempDir(), "candidate")
	testGit(t, f.Dir, "branch", r.Backup, r.Head)
	testGit(t, f.Dir, "branch", "backup/other", f.A)
	t.Cleanup(func() {
		if other := testGit(t, f.Dir, "rev-parse", "backup/other"); other != f.A {
			t.Errorf("another backup moved to %s", other)
		}
	})
	tip := testGit(t, f.Dir, "commit-tree", r.Tree, "-p", r.Base, "-m", "replacement")
	testGit(t, f.Dir, "worktree", "add", "--detach", r.Worktree, tip)
	if err := saveRun(r); err != nil {
		t.Fatal(err)
	}
	return r, tip
}

func TestFinish(t *testing.T) {
	r, tip := preparedFinishRun(t)
	got, err := Finish(r.Root, r.ID)
	if err != nil || got != tip {
		t.Fatalf("Finish = %q, %v, want %s", got, err, tip)
	}
	if s, err := capture(r.Root, r.Branch); err != nil || s.Head != tip || s.Tree != r.Tree {
		t.Fatalf("final checkout = %+v, %v", s, err)
	}
	if _, err := os.Stat(r.Worktree); !errors.Is(err, os.ErrNotExist) {
		t.Errorf("candidate still present: %v", err)
	}
	if refs := testGit(t, r.Root, "for-each-ref", "refs/heads/"+r.Backup); refs != "" {
		t.Errorf("backup still present: %s", refs)
	}
	if _, err := loadRun(r.Root, r.ID); !errors.Is(err, os.ErrNotExist) {
		t.Errorf("run record still present: %v", err)
	}
}

func TestFinishBeforeBegin(t *testing.T) {
	f := fixture(t)
	s, err := capture(f.Dir, "main")
	if err != nil {
		t.Fatal(err)
	}
	r, err := newRun(s, f.B)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := Finish(f.Dir, r.ID); err == nil || !strings.Contains(err.Error(), "begin") {
		t.Errorf("expected unprepared run error, got %v", err)
	}
}

func TestFinishRetainsRecoveryState(t *testing.T) {
	for _, tc := range []string{"different tree", "dirty original", "switched", "new commit", "moved backup", "locked candidate"} {
		t.Run(tc, func(t *testing.T) {
			r, tip := preparedFinishRun(t)
			wantBranch, wantBackup := r.Head, r.Head
			switch tc {
			case "different tree":
				testGit(t, r.Worktree, "switch", "--detach", r.Base)
			case "dirty original":
				if err := os.WriteFile(filepath.Join(r.Root, "untracked"), nil, 0600); err != nil {
					t.Fatal(err)
				}
			case "switched":
				testGit(t, r.Root, "switch", "-c", "other")
			case "new commit":
				testGit(t, r.Root, "commit", "--allow-empty", "-m", "concurrent change")
				wantBranch = testGit(t, r.Root, "rev-parse", "HEAD")
			case "moved backup":
				testGit(t, r.Root, "branch", "-f", r.Backup, r.Base)
				wantBackup = r.Base
			case "locked candidate":
				testGit(t, r.Root, "worktree", "lock", r.Worktree)
				wantBranch = tip // update succeeds, cleanup fails
			}
			got, err := Finish(r.Root, r.ID)
			if got != "" || err == nil || !strings.Contains(err.Error(), r.Backup) || !strings.Contains(err.Error(), r.Worktree) {
				t.Fatalf("expected recovery details, got %q, %v", got, err)
			}
			if wantBranch == tip && (!strings.Contains(err.Error(), "cleanup failed") || !strings.Contains(err.Error(), tip)) {
				t.Fatalf("missing update status: %v", err)
			}
			for branch, want := range map[string]string{r.Branch: wantBranch, r.Backup: wantBackup} {
				if v := testGit(t, r.Root, "rev-parse", "refs/heads/"+branch); v != want {
					t.Errorf("%s = %s, want %s", branch, v, want)
				}
			}
			if saved, err := loadRun(r.Root, r.ID); err != nil || saved != r {
				t.Fatalf("recovery record = %+v, %v", saved, err)
			}
			if _, err := os.Stat(r.Worktree); err != nil {
				t.Fatal(err)
			}
		})
	}
}

func TestFinishPreservesBackupCheckedOutElsewhere(t *testing.T) {
	r, tip := preparedFinishRun(t)
	other := filepath.Join(t.TempDir(), "recovery")
	testGit(t, r.Root, "worktree", "add", other, r.Backup)
	_, err := Finish(r.Root, r.ID)
	if err == nil || !strings.Contains(err.Error(), "checked out") || !strings.Contains(err.Error(), tip) {
		t.Fatalf("expected cleanup failure after update, got %v", err)
	}
	if head := testGit(t, other, "rev-parse", "HEAD"); head != r.Head {
		t.Errorf("recovery branch changed to %s", head)
	}
	if head := testGit(t, r.Root, "rev-parse", "HEAD"); head != tip {
		t.Errorf("target = %s, want %s", head, tip)
	}
}
