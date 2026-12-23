package squash

import (
	"encoding/json"
	"testing"
)

func TestRunJSON(t *testing.T) {
	want := Run{
		Snapshot: Snapshot{Root: "/project", GitDir: "/project/.git", Branch: "main", Head: "d", Tree: "tree"},
		ID:       "run", Base: "b", Backup: "backup/squash-run", Worktree: "/tmp/candidate",
	}
	data, err := json.Marshal(want)
	if err != nil {
		t.Fatal(err)
	}
	var got Run
	if err := json.Unmarshal(data, &got); err != nil {
		t.Fatal(err)
	}
	if got != want {
		t.Fatalf("decoded %+v, want %+v", got, want)
	}
}
