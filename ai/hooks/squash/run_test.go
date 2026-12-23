package squash

import (
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func runTestSnapshot(t *testing.T, f Fixture) Snapshot {
	t.Helper()
	return Snapshot{
		Root:   testGit(t, f.Dir, "rev-parse", "--show-toplevel"),
		GitDir: testGit(t, f.Dir, "rev-parse", "--absolute-git-dir"),
		Branch: "main",
		Head:   f.D,
		Tree:   testGit(t, f.Dir, "rev-parse", "HEAD^{tree}"),
	}
}

func TestRunLifecycle(t *testing.T) {
	f := fixture(t)
	snapshot := runTestSnapshot(t, f)
	type result struct {
		run Run
		err error
	}
	results := make(chan result, 2)
	for _, base := range []string{f.A, f.B} {
		go func(base string) {
			r, err := newRun(snapshot, base)
			results <- result{r, err}
		}(base)
	}
	first, second := <-results, <-results
	if first.err != nil || second.err != nil {
		t.Fatalf("newRun errors: %v, %v", first.err, second.err)
	}
	a, b := first.run, second.run
	if a.ID == b.ID || !validRunID(a.ID) || !validRunID(b.ID) {
		t.Fatalf("unexpected run IDs %q and %q", a.ID, b.ID)
	}

	a.Backup, a.Worktree = "backup/squash-"+a.ID, filepath.Join(t.TempDir(), "candidate")
	if err := saveRun(a); err != nil {
		t.Fatal(err)
	}
	subdir := filepath.Join(f.Dir, "nested")
	if err := os.Mkdir(subdir, 0700); err != nil {
		t.Fatal(err)
	}
	if got, err := loadRun(subdir, a.ID); err != nil || got != a {
		t.Fatalf("load from subdirectory = %+v, %v, want %+v", got, err, a)
	}
	if err := removeRun(a); err != nil {
		t.Fatal(err)
	}
	if _, err := loadRun(f.Dir, a.ID); !errors.Is(err, os.ErrNotExist) {
		t.Fatalf("load removed run: %v, want missing file", err)
	}
	if got, err := loadRun(f.Dir, b.ID); err != nil || got != b {
		t.Fatalf("load of surviving run = %+v, %v, want %+v", got, err, b)
	}
}

func TestRunRejectsDifferentCheckout(t *testing.T) {
	f := fixture(t)
	r, err := newRun(runTestSnapshot(t, f), f.B)
	if err != nil {
		t.Fatal(err)
	}
	linked := filepath.Join(t.TempDir(), "linked")
	testGit(t, f.Dir, "worktree", "add", "--detach", linked, f.D)
	if _, err := loadRun(linked, r.ID); !errors.Is(err, os.ErrNotExist) {
		t.Fatalf("load from other worktree: %v, want missing record", err)
	}

	// Moving the record into another worktree's Git directory does not rebind it.
	dir := filepath.Join(testGit(t, linked, "rev-parse", "--absolute-git-dir"), runRecordsDir)
	if err := os.Mkdir(dir, 0700); err != nil {
		t.Fatal(err)
	}
	writeRunTestRecord(t, filepath.Join(dir, r.ID+".json"), r)
	if _, err := loadRun(linked, r.ID); err == nil {
		t.Fatal("load accepted a record copied from another worktree")
	}
}

func TestRunRejectsDamagedRecords(t *testing.T) {
	f := fixture(t)
	r, err := newRun(runTestSnapshot(t, f), f.B)
	if err != nil {
		t.Fatal(err)
	}
	path := filepath.Join(r.GitDir, runRecordsDir, r.ID+".json")
	if err := os.WriteFile(path, []byte("not JSON"), 0600); err != nil {
		t.Fatal(err)
	}
	if _, err := loadRun(f.Dir, r.ID); err == nil {
		t.Fatal("load accepted malformed JSON")
	}

	tests := []struct {
		name   string
		damage func(*Run)
	}{
		{"wrong id", func(r *Run) { r.ID = strings.Repeat("0", 32) }},
		{"wrong git directory", func(r *Run) { r.GitDir = r.Root }},
		{"relative root", func(r *Run) { r.Root = "." }},
		{"short object id", func(r *Run) { r.Base = r.Base[:8] }},
		{"nonhex object id", func(r *Run) { r.Tree = strings.Repeat("x", len(r.Tree)) }},
		{"invalid branch", func(r *Run) { r.Branch = "../branch" }},
		{"partial preparation", func(r *Run) { r.Worktree = filepath.Join(r.Root, "candidate") }},
		{"backup belongs to another run", func(r *Run) {
			r.Backup = "backup/squash-" + strings.Repeat("0", 32)
			r.Worktree = filepath.Join(r.Root, "candidate")
		}},
		{"relative candidate", func(r *Run) {
			r.Backup = "backup/squash-" + r.ID
			r.Worktree = "candidate"
		}},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			damaged := r
			test.damage(&damaged)
			writeRunTestRecord(t, path, damaged)
			if _, err := loadRun(f.Dir, r.ID); err == nil {
				t.Fatal("load accepted damaged record")
			}
		})
	}
	if _, err := loadRun(f.Dir, "../"+r.ID); err == nil || !strings.Contains(err.Error(), "invalid squash run ID") {
		t.Fatalf("load with traversal ID: %v, want invalid ID error", err)
	}
	r.ID = "../" + r.ID
	if err := saveRun(r); err == nil {
		t.Fatal("save accepted traversal ID")
	}
	if err := removeRun(r); err == nil {
		t.Fatal("remove accepted traversal ID")
	}
}

func TestRunAcceptsFullSHA256IDs(t *testing.T) {
	f := fixture(t)
	s := runTestSnapshot(t, f)
	s.Head, s.Tree = strings.Repeat("1", 64), strings.Repeat("2", 64)
	r, err := newRun(s, strings.Repeat("3", 64))
	if err != nil {
		t.Fatal(err)
	}
	if got, err := loadRun(f.Dir, r.ID); err != nil || got != r {
		t.Fatalf("load SHA-256 record = %+v, %v, want %+v", got, err, r)
	}
}

func writeRunTestRecord(t *testing.T, path string, r Run) {
	t.Helper()
	data, err := json.Marshal(r)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(path, data, 0600); err != nil {
		t.Fatal(err)
	}
}
