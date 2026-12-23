package squash

import (
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"testing"
)

func TestHandleHookAcceptsBothClients(t *testing.T) {
	tests := []struct {
		name  string
		input string
		cwd   string
		want  Options
	}{
		{
			name:  "Codex",
			input: `{"session_id":"session","turn_id":"turn","transcript_path":null,"cwd":"/checkout with spaces","hook_event_name":"UserPromptSubmit","model":"model","permission_mode":"default","prompt":"$squash --base HEAD~2 --head HEAD"}`,
			cwd:   "/checkout with spaces",
			want:  Options{Base: "HEAD~2", Head: "HEAD", Branch: "main"},
		},
		{
			name:  "Claude Code",
			input: `{"session_id":"session","transcript_path":"/path/to/log.jsonl","cwd":"/checkout","hook_event_name":"UserPromptSubmit","permission_mode":"default","prompt":"/squash --branch feature/foo -- preserve the merge resolution"}`,
			cwd:   "/checkout",
			want:  Options{Base: "origin/main", Branch: "feature/foo", Hint: "preserve the merge resolution"},
		},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			var out bytes.Buffer
			calls := 0
			err := HandleHook(strings.NewReader(test.input), &out, func(cwd string, options Options) (string, error) {
				calls++
				if cwd != test.cwd || options != test.want {
					t.Errorf("accept(%q, %+v), want accept(%q, %+v)", cwd, options, test.cwd, test.want)
				}
				return "invocation-id", nil
			})
			if err != nil || calls != 1 {
				t.Fatalf("HandleHook error = %v, accept called %d times", err, calls)
			}

			want := map[string]any{
				"hookSpecificOutput": map[string]any{
					"hookEventName":     "UserPromptSubmit",
					"additionalContext": "squash run invocation-id",
				},
			}
			if got := decodeHookTestOutput(t, out.Bytes()); !reflect.DeepEqual(got, want) {
				t.Errorf("hook output = %#v, want %#v", got, want)
			}
		})
	}
}

func TestHandleHookSkipsValidationForUnrelatedAndInvalidPrompts(t *testing.T) {
	tests := []struct {
		name   string
		input  string
		reason string
	}{
		{"unrelated", `{"prompt":"Can you explain /squash?","cwd":"/no-checkout"}`, ""},
		{"unknown option", `{"prompt":"/squash --force","cwd":"/checkout"}`, "Usage: /squash"},
		{"missing cwd", `{"prompt":"$squash"}`, "missing the working directory (cwd)"},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			var out bytes.Buffer
			err := HandleHook(strings.NewReader(test.input), &out, func(string, Options) (string, error) {
				t.Fatal("unexpected validation call")
				return "", nil
			})
			if err != nil {
				t.Fatal(err)
			}
			if test.reason == "" {
				if out.Len() != 0 {
					t.Errorf("unrelated prompt produced output %q", out.String())
				}
				return
			}

			got := decodeHookTestOutput(t, out.Bytes())
			reason, _ := got["reason"].(string)
			if len(got) != 2 || got["decision"] != "block" || !strings.Contains(reason, test.reason) {
				t.Errorf("hook output = %#v, want block with reason containing %q", got, test.reason)
			}
		})
	}
}

func TestHandleHookReturnsEscapedValidationRejection(t *testing.T) {
	cwd := filepath.Join(t.TempDir(), "absent")
	input := fmt.Sprintf(`{"prompt":"$squash","cwd":%q}`, cwd)
	reason := fmt.Sprintf("working directory %q is unavailable\nChoose another worktree.", cwd)
	var out bytes.Buffer
	err := HandleHook(strings.NewReader(input), &out, func(gotCWD string, _ Options) (string, error) {
		if gotCWD != cwd {
			t.Errorf("accept cwd = %q, want %q", gotCWD, cwd)
		}
		if _, err := os.Stat(gotCWD); !errors.Is(err, os.ErrNotExist) {
			t.Fatalf("stat %q = %v, want nonexistent directory", gotCWD, err)
		}
		return "", errors.New(reason)
	})
	if err != nil {
		t.Fatal(err)
	}
	want := map[string]any{"decision": "block", "reason": reason}
	if got := decodeHookTestOutput(t, out.Bytes()); !reflect.DeepEqual(got, want) {
		t.Errorf("hook output = %#v, want %#v", got, want)
	}
}

func TestHandleHookRejectsMalformedJSON(t *testing.T) {
	var out bytes.Buffer
	input := strings.NewReader(`{"prompt":"$squash","cwd":"/checkout"} trailing text`)
	err := HandleHook(input, &out, func(string, Options) (string, error) {
		t.Fatal("unexpected validation call")
		return "", nil
	})
	if err == nil || out.Len() != 0 {
		t.Errorf("HandleHook error = %v, output = %q, want an input error and no output", err, out.String())
	}
}

func decodeHookTestOutput(t *testing.T, data []byte) map[string]any {
	t.Helper()
	var output map[string]any
	if err := json.Unmarshal(data, &output); err != nil {
		t.Fatalf("invalid hook output %q: %v", data, err)
	}
	return output
}
