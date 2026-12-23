package squash

import (
	"bytes"
	"encoding/json"
	"fmt"
)

const (
	hookCommand       = `"$HOME/.local/bin/ai-squash-skill-hook" hook`
	hookStatus        = "Validate squash requests"
	legacyHookCommand = `"$HOME/.local/bin/dotfiles-ai" hook`
)

type object = map[string]any

// MergeHooks applies managed preferences and ensures a single submission
// handler. Keep the original formatting when the settings already match.
func MergeHooks(current, preferences []byte) ([]byte, error) {
	settings, err := readObject(current)
	if err != nil {
		return nil, fmt.Errorf("local settings: %w", err)
	}
	prefs, err := readObject(preferences)
	if err != nil {
		return nil, fmt.Errorf("preferences: %w", err)
	}
	if _, exists := prefs["hooks"]; exists {
		return nil, fmt.Errorf("preferences cannot replace local hooks")
	}

	before, err := json.MarshalIndent(settings, "", "  ")
	if err != nil {
		return nil, err
	}
	if err := applyPreferences(settings, prefs); err != nil {
		return nil, err
	}
	events, err := childObject(settings, "hooks")
	if err != nil {
		return nil, err
	}
	if err := mergeSubmissionHooks(events); err != nil {
		return nil, err
	}
	after, err := json.MarshalIndent(settings, "", "  ")
	if err != nil {
		return nil, err
	}
	if bytes.Equal(before, after) {
		return current, nil
	}
	return append(after, '\n'), nil
}

func readObject(data []byte) (object, error) {
	if len(data) == 0 {
		return object{}, nil
	}
	// Keep large numeric settings exact when rewriting the file.
	decoder := json.NewDecoder(bytes.NewReader(data))
	decoder.UseNumber()
	var value object
	if err := decoder.Decode(&value); err != nil {
		return nil, err
	}
	if value == nil || !json.Valid(data) {
		return nil, fmt.Errorf("expected one JSON object")
	}
	return value, nil
}

func childObject(parent object, key string) (object, error) {
	if _, found := parent[key]; !found {
		parent[key] = object{}
	}
	value, ok := parent[key].(object)
	if !ok {
		return nil, fmt.Errorf("%s must be an object", key)
	}
	return value, nil
}

func applyPreferences(settings, prefs object) error {
	for key, value := range prefs {
		if nested, ok := value.(object); ok {
			child, err := childObject(settings, key)
			if err != nil {
				return err
			}
			if err := applyPreferences(child, nested); err != nil {
				return fmt.Errorf("%s: %w", key, err)
			}
			continue
		}
		switch settings[key].(type) {
		case object, []any:
			return fmt.Errorf("refusing to replace structured setting %s", key)
		}
		settings[key] = value
	}
	return nil
}

func mergeSubmissionHooks(events object) error {
	const event = "UserPromptSubmit"
	groups, ok := events[event].([]any)
	if _, exists := events[event]; exists && !ok {
		return fmt.Errorf("hooks.%s must be an array", event)
	}
	kept := groups[:0]
	registered := false
	for _, raw := range groups {
		group, ok := raw.(object)
		if !ok {
			return fmt.Errorf("expected a %s hook group", event)
		}
		handlers, ok := group["hooks"].([]any)
		if !ok {
			return fmt.Errorf("%s group needs a hooks array", event)
		}
		remaining := handlers[:0]
		for _, item := range handlers {
			handler, ok := item.(object)
			if !ok {
				return fmt.Errorf("expected a %s handler object", event)
			}
			command := handler["command"]
			if handler["type"] == "command" && (command == hookCommand || command == legacyHookCommand) {
				if registered {
					continue
				}
				// Upgrade the first registration in place to preserve its options and order.
				handler["command"] = hookCommand
				if handler["statusMessage"] == nil || handler["statusMessage"] == "" {
					handler["statusMessage"] = hookStatus
				}
				registered = true
			}
			remaining = append(remaining, handler)
		}
		// Keep group metadata such as a matcher even if all hooks were duplicates.
		if len(remaining) > 0 || len(handlers) == 0 || len(group) > 1 {
			group["hooks"] = remaining
			kept = append(kept, group)
		}
	}
	if !registered {
		command := object{"type": "command", "command": hookCommand, "statusMessage": hookStatus}
		kept = append(kept, object{"hooks": []any{command}})
	}
	events[event] = kept
	return nil
}
