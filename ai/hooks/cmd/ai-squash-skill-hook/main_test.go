package main

import (
	"bytes"
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestInvalidCommand(t *testing.T) {
	for _, args := range [][]string{
		nil, {"unknown"}, {"hook", "extra"}, {"begin"}, {"finish", "id", "extra"},
		{"begin", "../bad"}, {"finish", "bad"}, {"config"}, {"config", ""}, {"config", "a", "b", "c"},
	} {
		var out bytes.Buffer
		if err := run(args, strings.NewReader("{}"), &out); err == nil || out.Len() != 0 {
			t.Errorf("args %q: got output %q, error %v", args, out.String(), err)
		}
	}
}

func TestHook(t *testing.T) {
	t.Setenv("PATH", t.TempDir()) // No Git available.
	var out bytes.Buffer
	if err := run([]string{"hook"}, strings.NewReader(`{"prompt":"hello"}`), &out); err != nil || out.Len() != 0 {
		t.Fatalf("unrelated prompt: output %q, error %v", out.String(), err)
	}
	if err := run([]string{"hook"}, strings.NewReader(`{"prompt":"$squash --invalid"}`), &out); err != nil {
		t.Fatal(err)
	}
	var block struct{ Decision, Reason string }
	if err := json.Unmarshal(out.Bytes(), &block); err != nil || block.Decision != "block" || !strings.Contains(block.Reason, "Usage") {
		t.Errorf("expected JSON block with usage, got %q, %v", out.String(), err)
	}
}

func TestConfigPrintsWithoutWriting(t *testing.T) {
	dir := t.TempDir()
	dest := filepath.Join(dir, "settings.json")
	prefs := filepath.Join(dir, "prefs.json")
	var out bytes.Buffer
	if err := run([]string{"config", dest}, nil, &out); err != nil || !json.Valid(out.Bytes()) {
		t.Fatalf("missing destination: %q, %v", out.String(), err)
	}
	if _, err := os.Stat(dest); !errors.Is(err, os.ErrNotExist) {
		t.Fatalf("config created destination: %v", err)
	}
	const original = `{"local":true}`
	if err := os.WriteFile(dest, []byte(original), 0600); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(prefs, []byte(`{"theme":"auto"}`), 0600); err != nil {
		t.Fatal(err)
	}
	out.Reset()
	if err := run([]string{"config", dest, prefs}, nil, &out); err != nil {
		t.Fatal(err)
	}
	var settings map[string]any
	if err := json.Unmarshal(out.Bytes(), &settings); err != nil || settings["theme"] != "auto" || settings["local"] != true || settings["hooks"] == nil {
		t.Fatalf("unexpected settings %q, %v", out.String(), err)
	}
	if got, err := os.ReadFile(dest); err != nil || string(got) != original {
		t.Fatalf("config changed destination to %q, %v", got, err)
	}
	for _, args := range [][]string{{"config", dir}, {"config", dest, prefs + ".absent"}} {
		out.Reset()
		if err := run(args, nil, &out); err == nil || out.Len() != 0 {
			t.Fatalf("args %q: output %q, error %v", args, out.String(), err)
		}
	}
}
