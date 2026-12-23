package squash

import (
	"errors"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

func TestGit(t *testing.T) {
	home := t.TempDir()
	t.Setenv("HOME", home)
	t.Setenv("XDG_CONFIG_HOME", home)
	t.Setenv("GIT_CONFIG_GLOBAL", os.DevNull)
	t.Setenv("GIT_CONFIG_NOSYSTEM", "1")

	dir := filepath.Join(t.TempDir(), "repository with spaces ")
	if err := os.Mkdir(dir, 0o755); err != nil {
		t.Fatal(err)
	}
	dir, err := filepath.EvalSymlinks(dir)
	if err != nil {
		t.Fatal(err)
	}

	if _, err := git(dir, "init", "--quiet", "--template="); err != nil {
		t.Fatal(err)
	}

	t.Run("uses the supplied directory", func(t *testing.T) {
		inherited := t.TempDir()
		t.Setenv("GIT_DIR", filepath.Join(inherited, ".git"))
		t.Setenv("GIT_WORK_TREE", inherited)
		t.Setenv("GIT_INDEX_FILE", filepath.Join(inherited, "index"))

		got, err := git(dir, "rev-parse", "--show-toplevel")
		if err != nil || got != dir {
			t.Fatalf("worktree = %q, %v; want %q", got, err, dir)
		}
	})

	t.Run("preserves literal arguments", func(t *testing.T) {
		value := "value; $(touch executed) & | *"
		if _, err := git(dir, "config", "--local", "squash.literal", value); err != nil {
			t.Fatal(err)
		}
		got, err := git(dir, "config", "--local", "--get", "squash.literal")
		if err != nil || got != value {
			t.Fatalf("config value = %q, %v; want %q", got, err, value)
		}
		if _, err := os.Stat(filepath.Join(dir, "executed")); !errors.Is(err, os.ErrNotExist) {
			t.Fatalf("stat executed = %v; want missing file", err)
		}
	})

	t.Run("disables credential prompts", func(t *testing.T) {
		missingHelper := filepath.Join(home, "missing-askpass")
		t.Setenv("GIT_ASKPASS", missingHelper)
		t.Setenv("SSH_ASKPASS", missingHelper)
		t.Setenv("GIT_TERMINAL_PROMPT", "1")
		t.Setenv("LC_ALL", "C")
		cmd := gitCommand(dir, "-c", "core.askPass="+missingHelper, "credential", "fill")
		cmd.Stdin = strings.NewReader("protocol=https\nhost=example.invalid\n\n")
		out, err := cmd.CombinedOutput()
		if err == nil || !strings.Contains(string(out), "terminal prompts disabled") ||
			strings.Contains(string(out), missingHelper) {
			t.Fatalf("credential fill = %q, %v; want prompts disabled without invoking askpass", out, err)
		}
	})

	t.Run("separates diagnostics and retains exit status", func(t *testing.T) {
		got, err := git(dir, "rev-parse", "--verify", "HEAD")
		var exit *exec.ExitError
		if got != "" || !errors.As(err, &exit) || exit.ExitCode() != 128 {
			t.Fatalf("rev-parse = %q, %v; want empty stdout and exit status 128", got, err)
		}
		if diagnostic := strings.TrimSpace(string(exit.Stderr)); diagnostic == "" || !strings.Contains(err.Error(), diagnostic) {
			t.Fatalf("rev-parse error = %v; want stderr diagnostic %q", err, diagnostic)
		}

		_, err = git(dir, "config", "--local", "--get", "squash.missing")
		if !errors.As(err, &exit) || exit.ExitCode() != 1 {
			t.Fatalf("config error = %v; want exit status 1", err)
		}
	})
}
