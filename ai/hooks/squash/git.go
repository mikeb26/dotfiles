package squash

import (
	"errors"
	"fmt"
	"os/exec"
	"slices"
	"strings"
)

func git(dir string, args ...string) (string, error) {
	cmd := gitCommand(dir, args...)
	out, err := cmd.Output()
	stdout := strings.TrimSuffix(string(out), "\n")
	if err == nil {
		return stdout, nil
	}

	var exit *exec.ExitError
	if errors.As(err, &exit) {
		if diagnostic := strings.TrimSpace(string(exit.Stderr)); diagnostic != "" {
			return stdout, fmt.Errorf("git: %s: %w", diagnostic, err)
		}
	}
	return stdout, err
}

func gitCommand(dir string, args ...string) *exec.Cmd {
	cmd := exec.Command("git", args...)
	cmd.Dir = dir
	// A Git hook can inherit repository-local settings. Clear them so Git
	// discovers the worktree, index and object store from dir.
	cmd.Env = slices.DeleteFunc(cmd.Environ(), func(entry string) bool {
		name, _, _ := strings.Cut(entry, "=")
		switch name {
		case "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_COMMON_DIR", "GIT_CONFIG",
			"GIT_CONFIG_COUNT", "GIT_CONFIG_PARAMETERS", "GIT_DIR", "GIT_GRAFT_FILE",
			"GIT_IMPLICIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_NO_REPLACE_OBJECTS",
			"GIT_OBJECT_DIRECTORY", "GIT_PREFIX", "GIT_QUARANTINE_PATH",
			"GIT_REPLACE_REF_BASE", "GIT_SHALLOW_FILE", "GIT_WORK_TREE":
			return true
		default:
			return false
		}
	})
	// Inspect the real commit graph, and avoid refreshing a user's index
	// as a side effect of checking status.
	// Force SSH to use the empty askpass helper instead of reading a tty.
	cmd.Env = append(cmd.Env, "GIT_NO_REPLACE_OBJECTS=1", "GIT_OPTIONAL_LOCKS=0",
		"GIT_TERMINAL_PROMPT=0", "GIT_ASKPASS=", "SSH_ASKPASS=", "SSH_ASKPASS_REQUIRE=force")
	return cmd
}
