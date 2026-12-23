package squash

import (
	"errors"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestValidateRecordsPinnedBase(t *testing.T) {
	f := fixture(t)
	testGit(t, f.Dir, "tag", "base", f.B)
	id, err := Validate(f.Dir, Options{Base: "base", Head: f.D, Branch: "main"})
	if err != nil {
		t.Fatal(err)
	}
	testGit(t, f.Dir, "tag", "-f", "base", f.C)

	got, err := loadRun(f.Dir, id)
	if err != nil {
		t.Fatal(err)
	}
	want := Run{
		Snapshot: Snapshot{
			Root:   testGit(t, f.Dir, "rev-parse", "--show-toplevel"),
			GitDir: testGit(t, f.Dir, "rev-parse", "--absolute-git-dir"),
			Branch: "main",
			Head:   f.D,
			Tree:   testGit(t, f.Dir, "rev-parse", "HEAD^{tree}"),
		},
		ID:   id,
		Base: f.B,
	}
	if got != want {
		t.Fatalf("saved run = %+v; want %+v", got, want)
	}
}

func TestValidateRejectsEditDuringFetch(t *testing.T) {
	f := fixture(t)
	testGit(t, f.Dir, "update-ref", originMainRef, f.A)
	hooks := t.TempDir()
	testGit(t, f.Dir, "config", "core.hooksPath", hooks)
	script := "#!/bin/sh\nif [ \"$1\" = committed ]; then echo edited >file.txt; fi\n"
	if err := os.WriteFile(filepath.Join(hooks, "reference-transaction"), []byte(script), 0700); err != nil {
		t.Fatal(err)
	}

	id, err := Validate(f.Dir, Options{Branch: "main", Base: "origin/main"})
	if id != "" || err == nil || !strings.Contains(err.Error(), "unstaged") {
		t.Fatalf("Validate = %q, %v; want rejection of edit during fetch", id, err)
	}
	if got, err := os.ReadFile(filepath.Join(f.Dir, "file.txt")); err != nil || string(got) != "edited\n" {
		t.Fatalf("edit during fetch = %q, %v", got, err)
	}
	if _, err := os.Stat(filepath.Join(f.Dir, ".git", runRecordsDir)); !errors.Is(err, os.ErrNotExist) {
		t.Fatalf("expected no run directory, got %v", err)
	}
}

func TestValidateRejection(t *testing.T) {
	for _, tc := range []struct {
		name    string
		wantErr string
		prepare func(t *testing.T, f Fixture) Options
	}{
		{
			name:    "published commit",
			wantErr: "is published on origin/main",
			prepare: func(t *testing.T, f Fixture) Options {
				return Options{Branch: "main", Base: f.A, Hint: "use --allow-published"}
			},
		},
		{
			name:    "fetch failure",
			wantErr: "fetch origin main",
			prepare: func(t *testing.T, f Fixture) Options {
				testGit(t, f.Origin, "update-ref", "-d", "refs/heads/main")
				return Options{Branch: "main", Base: f.A, AllowPublished: true}
			},
		},
		{
			name:    "dirty before fetch",
			wantErr: "worktree has staged, unstaged, or untracked changes",
			prepare: func(t *testing.T, f Fixture) Options {
				testGit(t, f.Origin, "fetch", f.Dir, "refs/heads/main:refs/heads/main")
				if err := os.WriteFile(filepath.Join(f.Dir, "file.txt"), []byte("uncommitted"), 0644); err != nil {
					t.Fatal(err)
				}
				return Options{Branch: "main", Base: "origin/main", AllowPublished: true}
			},
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			f := fixture(t)
			o := tc.prepare(t, f)
			refs := testGit(t, f.Dir, "for-each-ref", "--format=%(refname) %(objectname)")
			worktrees := testGit(t, f.Dir, "worktree", "list", "--porcelain")
			status := testGit(t, f.Dir, "status", "--porcelain")

			id, err := Validate(f.Dir, o)
			if id != "" || err == nil || !strings.Contains(err.Error(), tc.wantErr) {
				t.Fatalf("Validate = %q, %v; want no ID and error containing %q", id, err, tc.wantErr)
			}

			if got := testGit(t, f.Dir, "for-each-ref", "--format=%(refname) %(objectname)"); got != refs {
				t.Fatalf("refs = %q; want %q", got, refs)
			}
			if got := testGit(t, f.Dir, "worktree", "list", "--porcelain"); got != worktrees {
				t.Fatalf("worktrees = %q; want %q", got, worktrees)
			}
			if got := testGit(t, f.Dir, "status", "--porcelain"); got != status {
				t.Fatalf("status = %q; want %q", got, status)
			}
			gitDir := testGit(t, f.Dir, "rev-parse", "--absolute-git-dir")
			records, err := os.ReadDir(filepath.Join(gitDir, runRecordsDir))
			if len(records) != 0 || (err != nil && !errors.Is(err, os.ErrNotExist)) {
				t.Fatalf("run records = %v, %v; want no records", records, err)
			}
		})
	}
}
