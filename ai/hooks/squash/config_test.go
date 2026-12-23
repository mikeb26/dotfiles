package squash

import (
	"bytes"
	"encoding/json"
	"reflect"
	"testing"
)

func TestMergeHooks(t *testing.T) {
	const unnamed = `{"type":"command","command":"\"$HOME/.local/bin/ai-squash-skill-hook\" hook"}`
	const managed = `{"type":"command","command":"\"$HOME/.local/bin/ai-squash-skill-hook\" hook","statusMessage":"Validate squash requests"}`
	const legacy = `{"type":"command","command":"\"$HOME/.local/bin/dotfiles-ai\" hook"}`
	const first = `{"type":"command","command":"first"}`
	const last = `{"type":"command","command":"last"}`
	const minimal = `{"hooks":{"UserPromptSubmit":[{"hooks":[` + managed + `]}]}}`
	const custom = `{"hooks":{"UserPromptSubmit":[{"hooks":[{"type":"command","command":"\"$HOME/.local/bin/ai-squash-skill-hook\" hook","statusMessage":"My squash hook"}]}]}}`
	for _, tc := range []struct {
		name, current, prefs, want string
	}{
		{"empty", "", "", minimal},
		{"name existing hook", `{"hooks":{"UserPromptSubmit":[{"hooks":[` + unnamed + `]}]}}`, "", minimal},
		{"preserve custom name", custom, "", custom},
		{"already configured", "  " + minimal + "\n", "", "  " + minimal + "\n"},
		{"upgrade in place", `{"hooks":{"UserPromptSubmit":[{"hooks":[` + first + `,` + legacy + `,` + last + `]}]}}`, "",
			`{"hooks":{"UserPromptSubmit":[{"hooks":[` + first + `,` + managed + `,` + last + `]}]}}`},
		{"both command names", `{"hooks":{"UserPromptSubmit":[{"hooks":[` + managed + `,` + legacy + `]}]}}`, "", minimal},
		{"managed leaves", `{"theme":"dark","modelSettings":{"m":{"other":12345678901234567890}}}`,
			`{"theme":"auto","modelSettings":{"m":{"effort":"medium"}}}`,
			`{"theme":"auto","modelSettings":{"m":{"other":12345678901234567890,"effort":"medium"}},` + minimal[1:]},
		{"other handlers", `{"private":true,"hooks":{"Stop":[],"UserPromptSubmit":[{"matcher":"x","hooks":[` + first + `]}]}}`, "",
			`{"private":true,"hooks":{"Stop":[],"UserPromptSubmit":[{"matcher":"x","hooks":[` + first + `]},{"hooks":[` + managed + `]}]}}`},
		{"duplicate commands", `{"hooks":{"UserPromptSubmit":[{"hooks":[` + first + `,` + managed + `,` + managed + `]},
			{"hooks":[` + managed + `]},{"hooks":[` + managed + `,` + last + `]}]}}`, "",
			`{"hooks":{"UserPromptSubmit":[{"hooks":[` + first + `,` + managed + `]},{"hooks":[` + last + `]}]}}`},
		{"duplicate with matcher", `{"hooks":{"UserPromptSubmit":[{"hooks":[` + managed + `]},{"matcher":"x","hooks":[` + managed + `]}]}}`, "",
			`{"hooks":{"UserPromptSubmit":[{"hooks":[` + managed + `]},{"matcher":"x","hooks":[]}]}}`},
	} {
		t.Run(tc.name, func(t *testing.T) {
			out, err := MergeHooks([]byte(tc.current), []byte(tc.prefs))
			if err != nil {
				t.Fatal(err)
			}
			var actual, expected any
			decode := func(data []byte, dst *any) {
				t.Helper()
				d := json.NewDecoder(bytes.NewReader(data))
				d.UseNumber()
				if err := d.Decode(dst); err != nil {
					t.Fatal(err)
				}
			}
			decode(out, &actual)
			decode([]byte(tc.want), &expected)
			if !reflect.DeepEqual(actual, expected) || (tc.current == tc.want && string(out) != tc.current) {
				t.Fatalf("got %s, want %s", out, tc.want)
			}
			again, err := MergeHooks(out, []byte(tc.prefs))
			if err != nil || !bytes.Equal(out, again) {
				t.Fatalf("second merge changed output: %s, %v", again, err)
			}
		})
	}
}

func TestMergeHooksRejectsUnsafeChanges(t *testing.T) {
	for _, current := range []string{
		"{", "null", "[]", "{} {}", `{"hooks":false}`, `{"hooks":{"UserPromptSubmit":null}}`,
		`{"hooks":{"UserPromptSubmit":{}}}`, `{"hooks":{"UserPromptSubmit":[1]}}`,
		`{"hooks":{"UserPromptSubmit":[{"hooks":{}}]}}`, `{"hooks":{"UserPromptSubmit":[{"hooks":[1]}]}}`,
		`{"theme":{"private":true}}`, `{"modelSettings":[]}`,
	} {
		if _, err := MergeHooks([]byte(current), []byte(`{"theme":"auto","modelSettings":{"m":1}}`)); err == nil {
			t.Errorf("accepted %s", current)
		}
	}
	for _, prefs := range []string{"{", "null", `{"hooks":{}}`} {
		if _, err := MergeHooks(nil, []byte(prefs)); err == nil {
			t.Errorf("accepted preferences %s", prefs)
		}
	}
}
