package squash

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func beginTestRun(t *testing.T) (Fixture, Run) {
	t.Helper()
	f := fixture(t)
	t.Setenv("TMPDIR", t.TempDir())
	snapshot, err := capture(f.Dir, "main")
	if err != nil {
		t.Fatal(err)
	}
	r, err := newRun(snapshot, f.B)
	if err != nil {
		t.Fatal(err)
	}
	return f, r
}

func TestBeginPreparesRunOnce(t *testing.T) {
	f, r := beginTestRun(t)
	other := "refs/heads/backup/earlier-run"
	testGit(t, f.Dir, "update-ref", other, f.A)

	prepared, err := Begin(f.Dir, r.ID)
	if err != nil {
		t.Fatal(err)
	}
	if prepared.Backup != "backup/squash-"+r.ID {
		t.Fatalf("backup = %q", prepared.Backup)
	}
	if got := testGit(t, f.Dir, "rev-parse", "refs/heads/"+prepared.Backup); got != f.D {
		t.Errorf("backup tip = %q, want %q", got, f.D)
	}
	if got := testGit(t, prepared.Worktree, "rev-parse", "HEAD"); got != f.B {
		t.Errorf("candidate HEAD = %q, want %q", got, f.B)
	}
	if got := testGit(t, prepared.Worktree, "rev-parse", "--abbrev-ref", "HEAD"); got != "HEAD" {
		t.Errorf("candidate is on branch %q, want detached HEAD", got)
	}
	if info, err := os.Stat(prepared.Worktree); err != nil || info.Mode().Perm()&0077 != 0 {
		t.Errorf("candidate directory is not private: %v, %v", info, err)
	}
	if err := recheckCheckout(r, r.Head); err != nil {
		t.Fatal(err)
	}
	if got := testGit(t, f.Dir, "rev-parse", other); got != f.A {
		t.Errorf("earlier backup = %q, want %q", got, f.A)
	}
	if saved, err := loadRun(f.Dir, r.ID); err != nil || saved != prepared {
		t.Fatalf("saved run = %+v, %v, want %+v", saved, err, prepared)
	}
	if _, err := Begin(f.Dir, r.ID); err == nil || !strings.Contains(err.Error(), "already began") {
		t.Fatalf("second Begin = %v, want reuse rejection", err)
	}
}

func TestBeginRejectsExistingBackup(t *testing.T) {
	for _, name := range []string{"direct", "symbolic", "dangling"} {
		t.Run(name, func(t *testing.T) {
			f, r := beginTestRun(t)
			ref := "refs/heads/backup/squash-" + r.ID
			target := "refs/heads/main"
			switch name {
			case "direct":
				testGit(t, f.Dir, "update-ref", ref, f.A)
			case "symbolic":
				testGit(t, f.Dir, "symbolic-ref", ref, target)
			case "dangling":
				target = "refs/heads/absent"
				testGit(t, f.Dir, "symbolic-ref", ref, target)
			}
			if _, err := Begin(f.Dir, r.ID); err == nil || !strings.Contains(err.Error(), "backup/squash-"+r.ID) {
				t.Fatalf("Begin = %v, want existing backup error", err)
			}
			if name == "direct" {
				if got := testGit(t, f.Dir, "rev-parse", ref); got != f.A {
					t.Fatalf("existing backup = %q, want %q", got, f.A)
				}
			} else if got := testGit(t, f.Dir, "symbolic-ref", "--no-recurse", ref); got != target {
				t.Fatalf("existing symbolic backup = %q, want %q", got, target)
			}
		})
	}
}

func TestBeginRejectsChangedCheckout(t *testing.T) {
	tests := []struct {
		name string
		edit func(*testing.T, Fixture)
		want string
	}{
		{"dirty", func(t *testing.T, f Fixture) {
			if err := os.WriteFile(filepath.Join(f.Dir, "untracked"), []byte("new"), 0600); err != nil {
				t.Fatal(err)
			}
		}, "untracked"},
		{"changed tip", func(t *testing.T, f Fixture) {
			testGit(t, f.Dir, "commit", "--allow-empty", "-m", "later commit")
		}, "expected HEAD"},
		{"changed branch", func(t *testing.T, f Fixture) {
			testGit(t, f.Dir, "switch", "-c", "other")
		}, "expected branch"},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			f, r := beginTestRun(t)
			test.edit(t, f)
			if _, err := Begin(f.Dir, r.ID); err == nil || !strings.Contains(err.Error(), test.want) {
				t.Fatalf("Begin = %v, want %q", err, test.want)
			}
			if got := testGit(t, f.Dir, "for-each-ref", "refs/heads/backup/squash-"+r.ID); got != "" {
				t.Fatalf("unexpected backup %q", got)
			}
		})
	}
}

func TestBeginRejectsTempDirInsideCheckout(t *testing.T) {
	f, r := beginTestRun(t)
	// Git ignores its own directory, so this does not dirty the checkout.
	scratch := filepath.Join(r.GitDir, "scratch")
	if err := os.Mkdir(scratch, 0700); err != nil {
		t.Fatal(err)
	}
	link := filepath.Join(t.TempDir(), "link")
	if err := os.Symlink(scratch, link); err != nil {
		t.Fatal(err)
	}
	for _, path := range []string{r.Root, scratch, link, link + "/.."} {
		t.Setenv("TMPDIR", path)
		if _, err := Begin(f.Dir, r.ID); err == nil || !strings.Contains(err.Error(), "inside the original checkout") {
			t.Fatalf("Begin with TMPDIR %q = %v, want rejection", path, err)
		}
		if got := testGit(t, f.Dir, "for-each-ref", "refs/heads/backup/squash-"+r.ID); got != "" {
			t.Fatalf("unexpected backup %q", got)
		}
	}
	if err := recheckCheckout(r, r.Head); err != nil {
		t.Fatal(err)
	}
}

func TestBeginRetainsCandidateIfCheckoutHookChangesHEAD(t *testing.T) {
	for _, name := range []string{"moves HEAD", "attaches HEAD"} {
		t.Run(name, func(t *testing.T) {
			f, r := beginTestRun(t)
			hooks := t.TempDir()
			testGit(t, f.Dir, "config", "core.hooksPath", hooks)
			// Keep the tree clean so only checking HEAD can catch the change.
			head := testGit(t, f.Dir, "commit-tree", r.Base+"^{tree}", "-p", r.Base, "-m", "other tip")
			command := "git update-ref --no-deref HEAD " + head
			want := "expected candidate HEAD " + r.Base + ", found " + head
			if name == "attaches HEAD" {
				head = r.Base
				ref := "refs/heads/attached"
				testGit(t, f.Dir, "update-ref", ref, head)
				command = "git symbolic-ref HEAD " + ref
				want = "expected detached candidate HEAD"
			}
			if err := os.WriteFile(filepath.Join(hooks, "post-checkout"), []byte("#!/bin/sh\n"+command+"\n"), 0700); err != nil {
				t.Fatal(err)
			}
			_, err := Begin(f.Dir, r.ID)
			if err == nil || !strings.Contains(err.Error(), want) {
				t.Fatalf("Begin = %v, want %q", err, want)
			}
			backup := "backup/squash-" + r.ID
			if got := testGit(t, f.Dir, "rev-parse", "refs/heads/"+backup); got != f.D {
				t.Errorf("backup = %q, want %q", got, f.D)
			}
			entries, readErr := os.ReadDir(os.TempDir())
			if readErr != nil || len(entries) != 1 {
				t.Fatalf("temporary directory entries = %v, %v, want retained candidate", entries, readErr)
			}
			candidate, pathErr := filepath.EvalSymlinks(filepath.Join(os.TempDir(), entries[0].Name()))
			if pathErr != nil {
				t.Fatal(pathErr)
			}
			if got := testGit(t, candidate, "rev-parse", "HEAD"); got != head {
				t.Errorf("retained candidate HEAD = %q, want %q", got, head)
			}
			if !strings.Contains(err.Error(), backup) || !strings.Contains(err.Error(), candidate) {
				t.Errorf("Begin = %v, want retained backup %q and candidate %q", err, backup, candidate)
			}
			if saved, err := loadRun(f.Dir, r.ID); err != nil || saved != r {
				t.Errorf("run record = %+v, %v, want original record %+v", saved, err, r)
			}
		})
	}
}

func TestBeginRetainsBackupIfWorktreeCreationFails(t *testing.T) {
	f, r := beginTestRun(t)
	r.Base = strings.Repeat("f", len(r.Base))
	if err := saveRun(r); err != nil {
		t.Fatal(err)
	}
	backup := "backup/squash-" + r.ID
	if _, err := Begin(f.Dir, r.ID); err == nil || !strings.Contains(err.Error(), backup+" retained") {
		t.Fatalf("Begin = %v, want worktree failure and retained backup", err)
	}
	if got := testGit(t, f.Dir, "rev-parse", "refs/heads/"+backup); got != f.D {
		t.Fatalf("backup = %q, want %q", got, f.D)
	}
	if saved, err := loadRun(f.Dir, r.ID); err != nil || saved != r {
		t.Fatalf("run record = %+v, %v, want original record %+v", saved, err, r)
	}
	entries, err := os.ReadDir(os.TempDir())
	if err != nil || len(entries) != 0 {
		t.Fatalf("temporary directory entries = %v, %v, want no partial worktree", entries, err)
	}
}
