package squash

import (
	"errors"
	"fmt"
	"os"
	"os/exec"
	"slices"
	"strings"
)

func checkRange(dir, base, head, originMain string, allowPublished bool) error {
	if base == head {
		return fmt.Errorf("base %s equals HEAD; expected a strict ancestor", base)
	}
	if _, err := git(dir, "merge-base", "--is-ancestor", base, head); err != nil {
		if gitExitOne(err) {
			return fmt.Errorf("base %s must be an ancestor of HEAD %s", base, head)
		}
		return fmt.Errorf("check ancestry: %w", err)
	}
	if allowPublished {
		return nil
	}

	// Every published ancestor of HEAD is reachable from at least one
	// best common ancestor. Check all of them, including merged sides,
	// excluding the entire history preserved by base.
	common, err := git(dir, "merge-base", "--all", head, originMain)
	if gitExitOne(err) {
		return checkShallowPublication(dir, base, head, originMain)
	}
	if err != nil {
		return fmt.Errorf("check published history: %w", err)
	}
	args := append([]string{"rev-list", "-1", "^" + base}, strings.Fields(common)...)
	published, err := git(dir, append(args, "--")...)
	if err != nil {
		return fmt.Errorf("check published commits: %w", err)
	}
	if published != "" {
		return fmt.Errorf("commit %s is published on origin/main (%s); use --allow-published to include it", published, originMain)
	}
	// If the upstream tip itself is a common ancestor and was excluded
	// by base, its entire history is preserved, even in a shallow clone.
	if common == originMain {
		return nil
	}
	return checkShallowPublication(dir, base, head, originMain)
}

func checkShallowPublication(dir, base, head, originMain string) error {
	path, err := git(dir, "rev-parse", "--path-format=absolute", "--git-path", "shallow")
	if err != nil {
		return fmt.Errorf("locate shallow history: %w", err)
	}
	shallow, err := os.ReadFile(path)
	if errors.Is(err, os.ErrNotExist) {
		return nil
	}
	if err != nil {
		return fmt.Errorf("read shallow history: %w", err)
	}
	boundaries := strings.Fields(string(shallow))
	if len(boundaries) == 0 {
		return nil
	}

	// Git treats shallow commits as roots. Parents missing behind a
	// boundary reachable from base are already in the preserved history.
	roots, err := git(dir, "rev-list", "--max-parents=0", head, originMain, "^"+base, "--")
	if err != nil {
		return fmt.Errorf("check shallow history: %w", err)
	}
	for _, root := range strings.Fields(roots) {
		if slices.Contains(boundaries, root) {
			return fmt.Errorf("cannot rule out published commits on origin/main with shallow history at %s. Deepen the repository and try again", root)
		}
	}
	return nil
}

func gitExitOne(err error) bool {
	var exit *exec.ExitError
	return errors.As(err, &exit) && exit.ExitCode() == 1
}
