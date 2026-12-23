package squash

import (
	"strings"
	"testing"
)

func TestParseSquashOptions(t *testing.T) {
	tests := []struct {
		name   string
		prompt string
		want   Options
	}{
		{
			name:   "Claude defaults",
			prompt: "/squash",
			want:   Options{Base: "origin/main", Branch: "main"},
		},
		{
			name:   "Codex commit assertions",
			prompt: "$squash --base 2b743a1 --head 68d4afa --branch main",
			want:   Options{Base: "2b743a1", Head: "68d4afa", Branch: "main"},
		},
		{
			name:   "arbitrary order and relative revisions",
			prompt: " \t$squash\n--branch feature/foo --allow-published --head HEAD^2 --base main~3  ",
			want: Options{
				Base: "main~3", Head: "HEAD^2", Branch: "feature/foo", AllowPublished: true,
			},
		},
		{
			name:   "literal hint",
			prompt: "/squash --branch feature/foo -- keep  networking separate\n--allow-published -- --base ignored  ",
			want: Options{
				Base: "origin/main", Branch: "feature/foo",
				Hint: "keep  networking separate\n--allow-published -- --base ignored  ",
			},
		},
		{
			name:   "empty hint",
			prompt: "/squash --",
			want:   Options{Base: "origin/main", Branch: "main"},
		},
		{
			name:   "shell syntax remains argument data",
			prompt: "/squash --base $(false) --head `false` --branch feature/foo",
			want:   Options{Base: "$(false)", Head: "`false`", Branch: "feature/foo"},
		},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			got, recognized, err := Parse(test.prompt)
			if err != nil || !recognized || got != test.want {
				t.Fatalf("Parse(%q) = (%+v, %t, %v), want (%+v, true, nil)", test.prompt, got, recognized, err, test.want)
			}
		})
	}
}

func TestParseRejectsInvalidSquashOptions(t *testing.T) {
	tests := []struct {
		prompt string
		reason string
	}{
		{"/squash --base", "missing value for --base"},
		{"$squash --head --branch main", "missing value for --head"},
		{"/squash --branch -- a hint", "missing value for --branch"},
		{"$squash --force", `unknown option "--force"`},
		{"/squash --base=main", `unknown option "--base=main"`},
		{"$squash extra", `unexpected positional argument "extra"`},
		{"/squash --allow-published false", `unexpected positional argument "false"`},
	}
	for _, test := range tests {
		t.Run(test.prompt, func(t *testing.T) {
			_, recognized, err := Parse(test.prompt)
			usage := "Usage: " + strings.Fields(test.prompt)[0] + squashArguments
			if !recognized || err == nil || !strings.Contains(err.Error(), test.reason) || !strings.Contains(err.Error(), usage) {
				t.Fatalf("Parse(%q) recognized = %t, error = %v, want a recognized command with %q and %q", test.prompt, recognized, err, test.reason, usage)
			}
		})
	}
}

func TestParseIgnoresUnrelatedPrompts(t *testing.T) {
	for _, prompt := range []string{"", "  ", "Can you run /squash?", "docs mention $squash", "/squash-more", "$squash-more", "/squash--base"} {
		options, recognized, err := Parse(prompt)
		if options != (Options{}) || recognized || err != nil {
			t.Errorf("Parse(%q) = (%+v, %t, %v), want zero options and no match or error", prompt, options, recognized, err)
		}
	}
}
