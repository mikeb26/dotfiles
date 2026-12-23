package squash

import (
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

type Fixture struct {
	Dir    string
	Origin string
	A      string
	B      string
	C      string
	D      string
}

func fixture(t *testing.T) Fixture {
	t.Helper()
	root := t.TempDir()

	// Isolate all Git processes during the test, including production calls.
	for _, entry := range os.Environ() {
		key, value, _ := strings.Cut(entry, "=")
		if strings.HasPrefix(key, "GIT_") {
			t.Setenv(key, value)
			if err := os.Unsetenv(key); err != nil {
				t.Fatal(err)
			}
		}
	}
	t.Setenv("HOME", root)
	t.Setenv("XDG_CONFIG_HOME", filepath.Join(root, "config"))
	t.Setenv("GIT_CONFIG_NOSYSTEM", "1")
	t.Setenv("GIT_CONFIG_GLOBAL", os.DevNull)
	t.Setenv("GIT_TEMPLATE_DIR", "")
	t.Setenv("GIT_ALLOW_PROTOCOL", "file")
	t.Setenv("GIT_TERMINAL_PROMPT", "0")
	t.Setenv("GIT_EDITOR", "true")
	t.Setenv("GIT_AUTHOR_NAME", "Fixture Author")
	t.Setenv("GIT_AUTHOR_EMAIL", "fixture@example.test")
	t.Setenv("GIT_COMMITTER_NAME", "Fixture Author")
	t.Setenv("GIT_COMMITTER_EMAIL", "fixture@example.test")

	f := Fixture{
		Dir:    filepath.Join(root, "working copy"),
		Origin: filepath.Join(root, "origin.git"),
	}
	testGit(t, root, "init", "--initial-branch=main", f.Dir)
	testGit(t, root, "init", "--bare", "--initial-branch=main", f.Origin)
	commit := func(letter string) string {
		t.Helper()
		if err := os.WriteFile(filepath.Join(f.Dir, "file.txt"), []byte(letter+"\n"), 0644); err != nil {
			t.Fatal(err)
		}
		testGit(t, f.Dir, "add", "--", "file.txt")
		testGit(t, f.Dir, "commit", "-m", letter)
		return testGit(t, f.Dir, "rev-parse", "HEAD")
	}
	f.A = commit("A")
	f.B = commit("B")
	testGit(t, f.Origin, "fetch", f.Dir, "refs/heads/main:refs/heads/main")
	f.C = commit("C")
	f.D = commit("D")
	testGit(t, f.Dir, "remote", "add", "origin", f.Origin)
	testGit(t, f.Dir, "fetch", "origin", "refs/heads/main:refs/remotes/origin/main")
	return f
}

func testGit(t *testing.T, dir string, args ...string) string {
	t.Helper()
	cmd := exec.Command("git", args...)
	cmd.Dir = dir
	out, err := cmd.Output()
	if exit, ok := err.(*exec.ExitError); ok {
		t.Fatalf("git %q in %q: %v\n%s%s", args, dir, err, out, exit.Stderr)
	}
	if err != nil {
		t.Fatalf("git %q in %q: %v", args, dir, err)
	}
	return strings.TrimSuffix(string(out), "\n")
}

func TestFixture(t *testing.T) {
	f := fixture(t)
	commits := []string{f.A, f.B, f.C, f.D}
	parents := []string{f.A, f.B + " " + f.A, f.C + " " + f.B, f.D + " " + f.C}
	if got, want := testGit(t, f.Dir, "rev-list", "--reverse", "--parents", "HEAD"), strings.Join(parents, "\n"); got != want {
		t.Fatalf("history = %q, want %q", got, want)
	}
	if got := testGit(t, f.Dir, "symbolic-ref", "HEAD"); got != "refs/heads/main" {
		t.Fatalf("HEAD points to %q, want refs/heads/main", got)
	}
	if got := testGit(t, f.Origin, "rev-parse", "refs/heads/main"); got != f.B {
		t.Fatalf("bare origin main = %s, want %s", got, f.B)
	}
	if got := testGit(t, f.Dir, "rev-parse", "refs/remotes/origin/main"); got != f.B {
		t.Fatalf("origin/main = %s, want %s", got, f.B)
	}
	if got := testGit(t, f.Dir, "status", "--porcelain"); got != "" {
		t.Fatalf("working copy is dirty: %q", got)
	}
	trees := make(map[string]bool)
	for _, commit := range commits {
		tree := testGit(t, f.Dir, "rev-parse", commit+"^{tree}")
		if trees[tree] {
			t.Fatalf("commit %s repeats tree %s", commit, tree)
		}
		trees[tree] = true
	}
}
