package squash

import (
	"errors"
	"fmt"
	"os/exec"
	"strings"
)

const originMainRef = "refs/remotes/origin/main"

func resolve(s Snapshot, o Options) (base, originMain string, err error) {
	if _, err := git(s.Root, "remote", "get-url", "origin"); err != nil {
		return "", "", fmt.Errorf("find origin remote: %w", err)
	}
	// Fetch follows symbolic refs when updating its destination. Refuse a
	// symbolic tracking ref so the fetch cannot follow it to another ref.
	target, err := git(s.Root, "symbolic-ref", "--quiet", originMainRef)
	var exit *exec.ExitError
	switch {
	case err == nil:
		return "", "", fmt.Errorf("cannot refresh %s: it points to %s", originMainRef, target)
	case !errors.As(err, &exit) || exit.ExitCode() != 1:
		return "", "", fmt.Errorf("check %s before fetching: %w", originMainRef, err)
	}

	// The empty refmap disables opportunistic updates from remote.origin.fetch.
	// Fetch only main, even when the remote moved it backwards.
	fetched, err := git(s.Root, "fetch", "--porcelain", "--verbose", "--no-tags", "--no-prune", "--no-prune-tags",
		"--no-write-fetch-head", "--no-recurse-submodules", "--no-auto-maintenance",
		"--no-write-commit-graph", "--refmap=", "origin",
		"+refs/heads/main:"+originMainRef)
	if err != nil {
		return "", "", fmt.Errorf("fetch origin main: %w", err)
	}
	// Pin the new ID reported by fetch. Another process can already have
	// changed the tracking ref by the time we get control back. The first
	// field is a single flag, possibly a space, followed by old ID, new
	// ID and destination. --verbose includes up-to-date refs.
	_, update, _ := strings.Cut(fetched, " ")
	fields := strings.Fields(update)
	if len(fields) != 3 || fields[2] != originMainRef {
		return "", "", fmt.Errorf("fetch did not report a single update for %s", originMainRef)
	}
	originMain, err = resolveCommit(s.Root, fields[1])
	if err != nil {
		return "", "", fmt.Errorf("resolve fetched %s: %w", originMainRef, err)
	}
	resolveRevision := func(rev string) (string, error) {
		for _, name := range []string{"origin/main", originMainRef} {
			if rev == name {
				return originMain, nil
			}
			// Let Git apply ancestry operators to the fetched ID.
			if strings.HasPrefix(rev, name+"~") || strings.HasPrefix(rev, name+"^") {
				return resolveCommit(s.Root, originMain+rev[len(name):])
			}
		}
		return resolveCommit(s.Root, rev)
	}
	base, err = resolveRevision(o.Base)
	if err != nil {
		return "", "", fmt.Errorf("resolve base %q: %w", o.Base, err)
	}

	if o.Head != "" {
		expected, err := resolveRevision(o.Head)
		if err != nil {
			return "", "", fmt.Errorf("resolve expected HEAD %q: %w", o.Head, err)
		}
		if expected != s.Head {
			return "", "", fmt.Errorf("expected HEAD %s (%q), actual HEAD %s", expected, o.Head, s.Head)
		}
	}
	return base, originMain, nil
}

func resolveCommit(dir, rev string) (string, error) {
	// Resolve the expression before peeling so suffixes don't change its
	// meaning, for example with a :/message search.
	oid, err := git(dir, "rev-parse", "--verify", "--end-of-options", rev)
	if err != nil {
		return "", err
	}
	return git(dir, "rev-parse", "--verify", "--end-of-options", oid+"^{commit}")
}
