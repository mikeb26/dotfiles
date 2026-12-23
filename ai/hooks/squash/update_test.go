package squash

import (
	"errors"
	"fmt"
	"testing"
)

func TestUpdateTarget(t *testing.T) {
	f := fixture(t)
	for _, tc := range []string{"success", "moved target", "switched branch", "detached", "moved backup", "missing backup", "symbolic backup"} {
		t.Run(tc, func(t *testing.T) {
			// Give each transaction its own checked-out branch and backup.
			branch := "feature/test"
			backup := "backup/squash-test"
			testGit(t, f.Dir, "switch", "-C", branch, f.D)
			testGit(t, f.Dir, "branch", "-f", backup, f.D)
			r := Run{Snapshot: Snapshot{Root: f.Dir, Branch: branch, Head: f.D}, Backup: backup}
			switch tc {
			case "moved target":
				testGit(t, f.Dir, "commit", "--allow-empty", "-m", "new tip")
			case "switched branch":
				testGit(t, f.Dir, "switch", "main")
			case "detached":
				testGit(t, f.Dir, "switch", "--detach")
			case "moved backup":
				testGit(t, f.Dir, "branch", "-f", backup, f.B)
			case "symbolic backup":
				testGit(t, f.Dir, "symbolic-ref", "refs/heads/"+backup, "refs/heads/"+branch)
			case "missing backup":
				testGit(t, f.Dir, "branch", "-D", backup)
			}
			before := testGit(t, f.Dir, "show-ref", "--heads")
			tip := testGit(t, f.Dir, "commit-tree", f.D+"^{tree}", "-p", f.B, "-m", "replacement")
			err := updateTarget(r, tip)
			if tc == "success" {
				if err != nil {
					t.Fatal(err)
				}
				if head := testGit(t, f.Dir, "rev-parse", "HEAD"); head != tip {
					t.Fatalf("HEAD = %s, want %s", head, tip)
				}
				if got := testGit(t, f.Dir, "rev-parse", backup); got != f.D {
					t.Fatalf("backup moved to %s", got)
				}
			} else {
				if err == nil {
					t.Fatal("accepted unsafe update")
				}
				if got := testGit(t, f.Dir, "show-ref", "--heads"); got != before {
					t.Fatalf("changed refs on rejection:\n%s\nwas:\n%s", got, before)
				}
			}
		})
	}
}

func TestPreparedUpdateLocksHEAD(t *testing.T) {
	f := fixture(t)
	testGit(t, f.Dir, "branch", "other", f.D)
	testGit(t, f.Dir, "branch", "backup/test", f.D)
	tip := testGit(t, f.Dir, "commit-tree", f.D+"^{tree}", "-p", f.B, "-m", "replacement")
	edits := fmt.Sprintf("verify refs/heads/backup/test\x00%s\x00update refs/heads/main\x00%s\x00%s\x00", f.D, tip, f.D)
	switchHead := func() error {
		_, err := git(f.Dir, "-c", "core.filesRefLockTimeout=1", "symbolic-ref", "HEAD", "refs/heads/other")
		return err
	}
	err := refTransaction(f.Dir, edits, func() error {
		if err := checkLockedRefs(f.Dir, "refs/heads/main", "refs/heads/backup/test"); err != nil {
			return err
		}
		// Try to switch after reading symbolic HEAD, before committing.
		if switchHead() == nil {
			return errors.New("HEAD could move during a prepared branch update")
		}
		return nil
	})
	if err != nil {
		t.Fatal(err)
	}
	if got := testGit(t, f.Dir, "rev-parse", "HEAD"); got != tip {
		t.Fatalf("HEAD = %s, want %s", got, tip)
	}
	if err := switchHead(); err != nil {
		t.Fatalf("switch outside the transaction: %v", err)
	}
}
