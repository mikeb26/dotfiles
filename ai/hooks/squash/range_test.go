package squash

import (
	"strings"
	"testing"
)

func TestCheckRange(t *testing.T) {
	f := fixture(t)
	// Neither another origin branch nor a different remote at HEAD counts.
	testGit(t, f.Dir, "update-ref", "refs/remotes/origin/other", f.D)
	testGit(t, f.Dir, "remote", "add", "transient", f.Dir)
	testGit(t, f.Dir, "fetch", "transient", "main")
	fork := testGit(t, f.Dir, "commit-tree", f.B+"^{tree}", "-p", f.B, "-m", "side")
	merge := testGit(t, f.Dir, "commit-tree", f.D+"^{tree}", "-p", f.D, "-p", fork, "-m", "merge")
	otherMerge := testGit(t, f.Dir, "commit-tree", f.A+"^{tree}", "-p", fork, "-p", f.C, "-m", "origin merge")
	unrelated := testGit(t, f.Dir, "commit-tree", f.A+"^{tree}", "-m", "unrelated")

	for _, tc := range []struct {
		name, base, head, origin string
		allow                    bool
		wantError                string
	}{
		{"unpublished", f.B, f.D, f.B, false, ""},
		{"published", f.A, f.D, f.B, false, f.B},
		{"override", f.A, f.D, f.B, true, ""},
		{"equal", f.D, f.D, f.B, true, "strict ancestor"},
		{"ahead", f.D, f.B, f.B, false, "ancestor"},
		{"diverged", fork, f.D, fork, true, "ancestor"},
		{"merged side", f.D, merge, fork, false, fork},
		{"multiple common ancestors", f.C, merge, otherMerge, false, fork},
		{"unrelated", f.B, f.D, unrelated, false, ""},
		{"bad base", "missing", f.D, f.B, true, "check ancestry"},
		{"bad origin", f.B, f.D, "missing", false, "check published history"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			err := checkRange(f.Dir, tc.base, tc.head, tc.origin, tc.allow)
			if tc.wantError == "" && err != nil {
				t.Fatal(err)
			}
			if tc.wantError != "" && (err == nil || !strings.Contains(err.Error(), tc.wantError)) {
				t.Fatalf("got %v, want an error containing %q", err, tc.wantError)
			}
		})
	}
}

func TestCheckRangeShallow(t *testing.T) {
	t.Run("upstream hides published commits", func(t *testing.T) {
		f := fixture(t)
		e := testGit(t, f.Dir, "commit-tree", f.D+"^{tree}", "-p", f.D, "-m", "E")
		testGit(t, f.Dir, "update-ref", "refs/heads/publish", e)
		testGit(t, f.Origin, "fetch", f.Dir, "refs/heads/publish:refs/heads/main")
		testGit(t, f.Dir, "fetch", "--depth=1", "origin", "main")
		if got := testGit(t, f.Dir, "rev-list", originMainRef); got != e {
			t.Fatalf("fetched upstream history = %q, want only %s", got, e)
		}

		err := checkRange(f.Dir, f.B, f.D, e, false)
		if err == nil || !strings.Contains(err.Error(), "shallow history") {
			t.Fatalf("checkRange = %v, want a shallow history error", err)
		}
		if err := checkRange(f.Dir, f.B, f.D, e, true); err != nil {
			t.Fatalf("checkRange with --allow-published: %v", err)
		}
	})

	t.Run("shallow local history can hide published commits", func(t *testing.T) {
		f := fixture(t)
		head := testGit(t, f.Dir, "commit-tree", f.D+"^{tree}", "-p", f.B, "-p", f.D, "-m", "merge")
		testGit(t, f.Origin, "fetch", f.Dir, "refs/heads/main:refs/heads/side")
		testGit(t, f.Dir, "fetch", "--depth=1", "origin", "side")
		if got := testGit(t, f.Dir, "rev-list", f.D); got != f.D {
			t.Fatalf("local side history = %q, want only %s", got, f.D)
		}
		if err := checkRange(f.Dir, f.B, head, f.B, false); err != nil {
			t.Fatalf("checkRange with preserved upstream: %v", err)
		}

		testGit(t, f.Dir, "update-ref", "refs/heads/publish", f.C)
		testGit(t, f.Origin, "fetch", f.Dir, "refs/heads/publish:refs/heads/main")
		testGit(t, f.Dir, "fetch", "origin", "main")
		err := checkRange(f.Dir, f.B, head, f.C, false)
		if err == nil || !strings.Contains(err.Error(), "shallow history") {
			t.Fatalf("checkRange = %v, want a shallow history error", err)
		}
	})

	t.Run("local commits above shallow upstream", func(t *testing.T) {
		f := fixture(t)
		testGit(t, f.Dir, "fetch", "--depth=1", "origin", "main")
		if got := testGit(t, f.Dir, "rev-list", originMainRef); got != f.B {
			t.Fatalf("fetched upstream history = %q, want only %s", got, f.B)
		}

		if err := checkRange(f.Dir, f.B, f.D, f.B, false); err != nil {
			t.Fatalf("checkRange above shallow upstream: %v", err)
		}
		err := checkRange(f.Dir, f.A, f.D, f.B, true)
		if err == nil || !strings.Contains(err.Error(), "must be an ancestor") {
			t.Fatalf("checkRange with --allow-published = %v, want an ancestry error", err)
		}
	})
}
