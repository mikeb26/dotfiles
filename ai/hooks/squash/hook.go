package squash

import (
	"encoding/json"
	"errors"
	"fmt"
	"io"
)

type hookOutput struct {
	Decision           string       `json:"decision,omitempty"`
	Reason             string       `json:"reason,omitempty"`
	HookSpecificOutput *hookContext `json:"hookSpecificOutput,omitempty"`
}

type hookContext struct {
	EventName         string `json:"hookEventName"`
	AdditionalContext string `json:"additionalContext"`
}

// HandleHook dispatches a UserPromptSubmit request and writes its JSON decision or context.
func HandleHook(in io.Reader, out io.Writer, accept func(string, Options) (string, error)) error {
	var input struct {
		Prompt string `json:"prompt"`
		CWD    string `json:"cwd"`
	}
	data, err := io.ReadAll(in)
	if err != nil {
		return fmt.Errorf("read hook input: %w", err)
	}
	if err := json.Unmarshal(data, &input); err != nil {
		return fmt.Errorf("decode hook input: %w", err)
	}

	options, recognized, err := Parse(input.Prompt)
	if !recognized {
		return nil
	}

	var id string
	if err == nil {
		if input.CWD == "" {
			err = errors.New("hook input is missing the working directory (cwd)")
		} else {
			id, err = accept(input.CWD, options)
		}
	}

	if err != nil {
		return json.NewEncoder(out).Encode(hookOutput{Decision: "block", Reason: err.Error()})
	}
	return json.NewEncoder(out).Encode(hookOutput{
		HookSpecificOutput: &hookContext{
			EventName:         "UserPromptSubmit",
			AdditionalContext: "squash run " + id,
		},
	})
}
