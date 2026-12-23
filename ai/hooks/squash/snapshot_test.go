package squash

import (
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

func TestCapture(t *testing.T) {
	f := fixture(t)
	dir := filepath.Join(f.Dir, "subdirectory")
	if err := os.Mkdir(dir, 0755); err != nil {
		t.Fatal(err)
	}
	want := Snapshot{
		Root:   f.Dir,
		GitDir: filepath.Join(f.Dir, ".git"),
		Branch: "main",
		Head:   f.D,
		Tree:   testGit(t, f.Dir, "rev-parse", f.D+"^{tree}"),
	}
	got, err := capture(dir, "main")
	if err != nil || got != want {
		t.Fatalf("capture = %+v, %v; want %+v", got, err, want)
	}

	linked := filepath.Join(t.TempDir(), "linked copy")
	testGit(t, f.Dir, "worktree", "add", "-b", "feature/foo", linked, f.C)
	gitFile, err := os.ReadFile(filepath.Join(linked, ".git"))
	if err != nil {
		t.Fatal(err)
	}
	want.Root = linked
	want.GitDir = strings.TrimSuffix(strings.TrimPrefix(string(gitFile), "gitdir: "), "\n")
	want.Branch = "feature/foo"
	want.Head = f.C
	want.Tree = testGit(t, f.Dir, "rev-parse", f.C+"^{tree}")
	got, err = capture(linked, "feature/foo")
	if err != nil || got != want {
		t.Fatalf("capture linked worktree = %+v, %v; want %+v", got, err, want)
	}
}

func TestCaptureRejectsWrongCheckout(t *testing.T) {
	f := fixture(t)
	testGit(t, f.Dir, "switch", "-c", "other")
	requireCaptureError(t, f.Dir, "main", `expected branch "main"`, `refs/heads/other`)

	// A tag of the same name forces Git's short symbolic ref to be less
	// predictable. The capture check compares the full branch ref.
	testGit(t, f.Dir, "tag", "other", f.C)
	if _, err := capture(f.Dir, "other"); err != nil {
		t.Fatalf("capture branch shadowed by tag: %v", err)
	}
	testGit(t, f.Dir, "switch", "--detach", f.D)
	requireCaptureError(t, f.Dir, "main", `expected branch "main"`, "detached HEAD")
	requireCaptureError(t, t.TempDir(), "main", "expected a Git worktree")
	requireCaptureError(t, f.Origin, "main", "expected a Git worktree")
}

func TestCaptureRejectsDirtyWorktree(t *testing.T) {
	f := fixture(t)
	writeSnapshotTestFile(t, f.Dir, "file.txt")
	requireCaptureError(t, f.Dir, "main", "unstaged")
	testGit(t, f.Dir, "add", "--", "file.txt")
	requireCaptureError(t, f.Dir, "main", "staged")
	testGit(t, f.Dir, "restore", "--source=HEAD", "--staged", "--worktree", "--", "file.txt")
	testGit(t, f.Dir, "config", "status.showUntrackedFiles", "no")
	writeSnapshotTestFile(t, f.Dir, "untracked.txt")
	requireCaptureError(t, f.Dir, "main", "untracked")
}

func TestCaptureRejectsDirtySubmodule(t *testing.T) {
	f := fixture(t)
	testGit(t, f.Dir, "submodule", "add", "--", f.Origin, "sub")
	testGit(t, f.Dir, "commit", "-m", "Add submodule")
	testGit(t, f.Dir, "config", "submodule.sub.ignore", "all")
	sub := filepath.Join(f.Dir, "sub")
	writeSnapshotTestFile(t, sub, "file.txt")
	requireCaptureError(t, f.Dir, "main", "changes")
	testGit(t, sub, "restore", "--", "file.txt")
	writeSnapshotTestFile(t, sub, "untracked.txt")
	requireCaptureError(t, f.Dir, "main", "changes")
}

func TestCaptureRejectsOperations(t *testing.T) {
	t.Run("merge", func(t *testing.T) {
		f := fixture(t)
		side := filepath.Join(t.TempDir(), "side")
		testGit(t, f.Dir, "worktree", "add", "--detach", side, f.B)
		writeSnapshotTestFile(t, side, "merge.txt")
		testGit(t, side, "add", "--", "merge.txt")
		testGit(t, side, "commit", "-m", "Side change")
		testGit(t, f.Dir, "merge", "--no-commit", "--no-ff", testGit(t, side, "rev-parse", "HEAD"))
		testGit(t, f.Dir, "restore", "--source=HEAD", "--staged", "--worktree", "--", "merge.txt")
		requireCaptureError(t, f.Dir, "main", "merge in progress")
	})
	t.Run("malformed merge state", func(t *testing.T) {
		f := fixture(t)
		writeSnapshotTestFile(t, f.Dir, ".git/MERGE_HEAD")
		requireCaptureError(t, f.Dir, "main", "MERGE_HEAD")
	})
	t.Run("cherry-pick", func(t *testing.T) {
		f := fixture(t)
		stopSnapshotTestGit(t, f.Dir, "cherry-pick", f.C)
		requireCaptureError(t, f.Dir, "main", "cherry-pick in progress")
	})
	t.Run("between cherry-picks", func(t *testing.T) {
		f := fixture(t)
		seq := filepath.Join(f.Dir, ".git", "sequencer")
		if err := os.Mkdir(seq, 0700); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(seq, "todo"), []byte("pick "+f.C+" C\n"), 0600); err != nil {
			t.Fatal(err)
		}
		requireCaptureError(t, f.Dir, "main", "cherry-pick in progress")
	})
	t.Run("rebase in linked worktree", func(t *testing.T) {
		f := fixture(t)
		linked := filepath.Join(t.TempDir(), "linked")
		testGit(t, f.Dir, "worktree", "add", "-b", "rebasing", linked, f.D)
		stopSnapshotTestGit(t, linked, "rebase", "--exec", "false", f.B)
		requireCaptureError(t, linked, "rebasing", "rebase in progress")
		if _, err := capture(f.Dir, "main"); err != nil {
			t.Fatalf("capture original during linked rebase: %v", err)
		}
	})
}

func TestRejectsPendingCherryPickWithCleanIndex(t *testing.T) {
	for _, backend := range []string{"files", "reftable"} {
		t.Run(backend, func(t *testing.T) {
			f := fixture(t)
			if backend == "reftable" {
				t.Setenv("LC_ALL", "C")
				dir := t.TempDir()
				cmd := exec.Command("git", "init", "--initial-branch=main", "--ref-format=reftable")
				cmd.Dir = dir
				if out, err := cmd.CombinedOutput(); err != nil {
					if strings.Contains(string(out), "unknown option") && strings.Contains(string(out), "ref-format") ||
						strings.Contains(string(out), "unknown ref storage format 'reftable'") {
						t.Skipf("Git does not support reftable: %s", out)
					}
					t.Fatalf("initialize reftable repository: %v\n%s", err, out)
				}
				testGit(t, dir, "fetch", f.Dir, "refs/heads/main")
				testGit(t, dir, "switch", "-C", "main", "FETCH_HEAD")
				f.Dir = dir
			}

			// A branch with this name must not be mistaken for operation state.
			testGit(t, f.Dir, "branch", "CHERRY_PICK_HEAD")
			r := prepareVerifyTestRun(t, f)
			setVerifyTestTip(t, r, f.B)

			pauseWithCleanIndex := func(dir string) {
				t.Helper()
				stopSnapshotTestGit(t, dir, "cherry-pick", f.C)
				testGit(t, dir, "restore", "--source=HEAD", "--staged", "--worktree", "--", "file.txt")
				if status := testGit(t, dir, "status", "--porcelain"); status != "" {
					t.Fatalf("pending cherry-pick has changes: %q", status)
				}
			}
			pauseWithCleanIndex(r.Worktree)
			requireVerifyError(t, r, "candidate worktree", "cherry-pick in progress")
			if _, err := capture(f.Dir, "main"); err != nil {
				t.Fatalf("capture original during candidate cherry-pick: %v", err)
			}
			pauseWithCleanIndex(f.Dir)
			requireCaptureError(t, f.Dir, "main", "cherry-pick in progress")
		})
	}
}

func stopSnapshotTestGit(t *testing.T, dir string, args ...string) {
	t.Helper()
	cmd := exec.Command("git", args...)
	cmd.Dir = dir
	if out, err := cmd.CombinedOutput(); err == nil {
		t.Fatalf("expected git %q to pause unsuccessfully: %s", args, out)
	}
}

func requireCaptureError(t *testing.T, dir, branch string, parts ...string) {
	t.Helper()
	got, err := capture(dir, branch)
	if err == nil || got != (Snapshot{}) {
		t.Fatalf("capture = %+v, %v; want a rejected snapshot", got, err)
	}
	for _, part := range parts {
		if !strings.Contains(err.Error(), part) {
			t.Errorf("capture error %q does not contain %q", err, part)
		}
	}
}

func writeSnapshotTestFile(t *testing.T, dir, name string) {
	t.Helper()
	if err := os.WriteFile(filepath.Join(dir, name), []byte("modified\n"), 0644); err != nil {
		t.Fatal(err)
	}
}

func TestCaptureChecksHiddenEditsWithoutChangingIndex(t *testing.T) {
	for _, flag := range []string{"--assume-unchanged", "--skip-worktree"} {
		t.Run(flag, func(t *testing.T) {
			f := fixture(t)
			path := "two words\nand a newline"
			testGit(t, f.Dir, "mv", "file.txt", path)
			testGit(t, f.Dir, "commit", "-m", "rename")
			testGit(t, f.Dir, "update-index", flag, "--", path)
			index := filepath.Join(f.Dir, ".git", "index")
			before, err := os.ReadFile(index)
			if err != nil {
				t.Fatal(err)
			}
			if _, err := capture(f.Dir, "main"); err != nil {
				t.Fatalf("clean checkout with %s: %v", flag, err)
			}
			writeSnapshotTestFile(t, f.Dir, path)
			requireCaptureError(t, f.Dir, "main", "changes")
			after, err := os.ReadFile(index)
			if err != nil || string(before) != string(after) {
				t.Fatalf("index changed: %v", err)
			}
		})
	}
}

func TestCaptureAllowsAbsentSparseFiles(t *testing.T) {
	f := fixture(t)
	testGit(t, f.Dir, "sparse-checkout", "set", "--no-cone", "/other")
	if _, err := os.Stat(filepath.Join(f.Dir, "file.txt")); !os.IsNotExist(err) {
		t.Fatalf("expected an absent sparse path, got %v", err)
	}
	if _, err := capture(f.Dir, "main"); err != nil {
		t.Fatal(err)
	}
}
