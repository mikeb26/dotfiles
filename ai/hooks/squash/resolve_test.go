package squash

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestResolveRefresh(t *testing.T) {
	f := fixture(t)
	s := Snapshot{Root: f.Dir, Head: f.D}
	o := Options{Base: "origin/main"}

	// Neither a same-named local branch nor the cached tracking ref is
	// authoritative. Also simulate a forced upstream update.
	testGit(t, f.Dir, "branch", "origin/main", f.A)
	testGit(t, f.Dir, "update-ref", originMainRef, f.C)
	base, origin, err := resolve(s, o)
	if err != nil || base != f.B || origin != f.B {
		t.Fatalf("resolve stale cache = %q, %q, %v; want %s twice", base, origin, err, f.B)
	}
	if got := testGit(t, f.Dir, "rev-parse", originMainRef); got != f.B {
		t.Fatalf("tracking ref = %s; want %s", got, f.B)
	}

	testGit(t, f.Dir, "update-ref", "-d", originMainRef)
	base, origin, err = resolve(s, o)
	if err != nil || base != f.B || origin != f.B {
		t.Fatalf("resolve missing cache = %q, %q, %v; want %s twice", base, origin, err, f.B)
	}

	_, _, err = resolve(s, Options{Base: f.A, Head: "origin/main"})
	if err == nil || !strings.Contains(err.Error(), f.B) || !strings.Contains(err.Error(), f.D) {
		t.Fatalf("resolve error = %v; want expected %s and actual %s", err, f.B, f.D)
	}

	// Advance the remote past the checkout without populating the new object
	// locally. Resolution must return the new origin ID as-is.
	testGit(t, f.Origin, "fetch", f.Dir, "refs/heads/main:refs/heads/main")
	advanced := testGit(t, f.Origin, "commit-tree", f.D+"^{tree}", "-p", f.D, "-m", "advance")
	testGit(t, f.Origin, "update-ref", "refs/heads/main", advanced)
	base, origin, err = resolve(s, o)
	if err != nil || base != advanced || origin != advanced {
		t.Fatalf("resolve advanced origin = %q, %q, %v; want %s twice", base, origin, err, advanced)
	}
}

func TestResolveFetchScope(t *testing.T) {
	f := fixture(t)
	testGit(t, f.Origin, "fetch", f.Dir, "refs/heads/main:refs/heads/main")
	testGit(t, f.Origin, "branch", "other", f.C)
	testGit(t, f.Origin, "tag", "remote-tag", f.D)
	testGit(t, f.Dir, "branch", "refmap", f.A)
	testGit(t, f.Dir, "tag", "local-tag", f.A)
	testGit(t, f.Dir, "update-ref", "refs/remotes/origin/obsolete", f.C)
	testGit(t, f.Dir, "config", "--add", "remote.origin.fetch", "+refs/heads/main:refs/heads/refmap")
	testGit(t, f.Dir, "config", "fetch.prune", "true")
	testGit(t, f.Dir, "config", "fetch.pruneTags", "true")
	testGit(t, f.Dir, "config", "remote.origin.prune", "true")
	testGit(t, f.Dir, "config", "remote.origin.pruneTags", "true")
	testGit(t, f.Dir, "config", "remote.origin.tagOpt", "--tags")

	refListing := func() string {
		return testGit(t, f.Dir, "for-each-ref", "--exclude="+originMainRef, "--format=%(refname) %(objectname)")
	}
	before := refListing()
	fetchHead := filepath.Join(f.Dir, ".git", "FETCH_HEAD")
	fetchBefore, err := os.ReadFile(fetchHead)
	if err != nil {
		t.Fatal(err)
	}
	_, origin, err := resolve(Snapshot{Root: f.Dir, Head: f.D}, Options{Base: "origin/main"})
	if err != nil || origin != f.D {
		t.Fatalf("resolve origin = %q, %v; want %s", origin, err, f.D)
	}
	if after := refListing(); after != before {
		t.Fatalf("unexpected ref changes\nbefore:\n%s\nafter:\n%s", before, after)
	}
	if after, err := os.ReadFile(fetchHead); err != nil || string(after) != string(fetchBefore) {
		t.Fatalf("FETCH_HEAD changed to %q (%v); want %q", after, err, fetchBefore)
	}
}

func TestResolveFetchFailure(t *testing.T) {
	for _, tt := range []struct {
		name    string
		prepare func(*testing.T, Fixture)
	}{
		{"missing branch", func(t *testing.T, f Fixture) {
			testGit(t, f.Origin, "update-ref", "-d", "refs/heads/main")
		}},
		{"inaccessible origin", func(t *testing.T, f Fixture) {
			testGit(t, f.Dir, "remote", "set-url", "origin", filepath.Join(t.TempDir(), "missing.git"))
		}},
	} {
		t.Run(tt.name, func(t *testing.T) {
			f := fixture(t)
			tt.prepare(t, f)
			_, _, err := resolve(Snapshot{Root: f.Dir, Head: f.D}, Options{Base: f.A, AllowPublished: true})
			if err == nil || !strings.Contains(err.Error(), "fetch origin main") {
				t.Fatalf("resolve error = %v; want failed fetch", err)
			}
			if got := testGit(t, f.Dir, "rev-parse", originMainRef); got != f.B {
				t.Fatalf("cached origin = %s; want %s", got, f.B)
			}
		})
	}
}

func TestResolveRejectsSymbolicTrackingRef(t *testing.T) {
	f := fixture(t)
	testGit(t, f.Dir, "branch", "other", f.A)
	testGit(t, f.Dir, "symbolic-ref", originMainRef, "refs/heads/other")

	_, _, err := resolve(Snapshot{Root: f.Dir, Head: f.D}, Options{Base: f.A})
	if err == nil || !strings.Contains(err.Error(), originMainRef) {
		t.Fatalf("resolve error = %v; want symbolic tracking ref rejection", err)
	}
	if got := testGit(t, f.Dir, "rev-parse", "refs/heads/other"); got != f.A {
		t.Fatalf("other branch = %s; want %s", got, f.A)
	}
}

func TestResolveExpressions(t *testing.T) {
	f := fixture(t)
	s := Snapshot{Root: f.Dir, Head: f.D}
	testGit(t, f.Dir, "tag", "-a", "base-tag", "-m", "annotated", f.A)
	for _, tt := range []struct {
		rev  string
		want string
	}{
		{"base-tag", f.A},
		{f.B[:12], f.B},
		{"main~1", f.C},
		{":/^B", f.B},
		{originMainRef, f.B},
	} {
		t.Run(tt.rev, func(t *testing.T) {
			base, origin, err := resolve(s, Options{Base: tt.rev, Head: f.D[:12]})
			if err != nil || base != tt.want || origin != f.B {
				t.Fatalf("resolve = %q, %q, %v; want %s, %s", base, origin, err, tt.want, f.B)
			}
		})
	}

	for _, rev := range []string{"unresolved", "--show-toplevel", "HEAD^{tree}", "HEAD:file.txt"} {
		t.Run(rev, func(t *testing.T) {
			_, _, err := resolve(s, Options{Base: rev})
			if err == nil || !strings.Contains(err.Error(), "resolve base") {
				t.Fatalf("resolve error = %v; want invalid base", err)
			}
		})
	}

	_, _, err := resolve(s, Options{Base: f.A, Head: "main~1"})
	if err == nil || !strings.Contains(err.Error(), f.C) || !strings.Contains(err.Error(), f.D) {
		t.Fatalf("resolve error = %v; want expected %s and actual %s", err, f.C, f.D)
	}
}

func TestResolvePinsFetchResult(t *testing.T) {
	f := fixture(t)
	testGit(t, f.Dir, "branch", "origin/main", f.D)
	testGit(t, f.Dir, "update-ref", originMainRef, f.D)
	// Simulate a concurrent writer moving the tracking ref as soon as
	// fetch updates it. The returned base must still be the fetched B.
	hooks := t.TempDir()
	testGit(t, f.Dir, "config", "core.hooksPath", hooks)
	script := "#!/bin/sh\nif [ \"$1\" = committed ]; then\n" +
		"  git -c core.hooksPath=/dev/null update-ref " + originMainRef + " " + f.A + "\nfi\n"
	if err := os.WriteFile(filepath.Join(hooks, "reference-transaction"), []byte(script), 0700); err != nil {
		t.Fatal(err)
	}
	base, origin, err := resolve(Snapshot{Root: f.Dir, Head: f.D}, Options{Base: "origin/main"})
	if current := testGit(t, f.Dir, "rev-parse", originMainRef); current != f.A {
		t.Fatalf("test did not move the tracking ref: got %s", current)
	}
	if err != nil || base != f.B || origin != f.B {
		t.Fatalf("resolve returned %q, %q, %v; want fetched %s", base, origin, err, f.B)
	}

	// Both options must use B's parent, even though the local branch
	// points to D and the tracking ref has already moved to A.
	for _, rev := range []string{"origin/main~1", "origin/main^", originMainRef + "~1", originMainRef + "^"} {
		base, origin, err := resolve(Snapshot{Root: f.Dir, Head: f.A}, Options{Base: rev, Head: rev})
		if err != nil || base != f.A || origin != f.B {
			t.Errorf("resolve %q = %q, %q, %v; want %s, %s", rev, base, origin, err, f.A, f.B)
		}
	}
}
