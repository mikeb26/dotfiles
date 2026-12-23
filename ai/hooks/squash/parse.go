package squash

import (
	"fmt"
	"strings"
	"unicode"
)

const squashArguments = " [--base <commit>] [--head <commit>] [--branch <name>] [--allow-published] [-- <hint>]"

// Parse reads the arguments of an exact leading /squash or $squash token.
// Its boolean reports whether the command was recognized, even on errors.
func Parse(prompt string) (Options, bool, error) {
	command, rest := nextSquashWord(prompt)
	if command != "/squash" && command != "$squash" {
		return Options{}, false, nil
	}

	options := Options{Base: "origin/main", Branch: "main"}
	for {
		var argument string
		argument, rest = nextSquashWord(rest)
		var destination *string
		switch argument {
		case "":
			return options, true, nil
		case "--":
			options.Hint = strings.TrimLeftFunc(rest, unicode.IsSpace)
			return options, true, nil
		case "--allow-published":
			options.AllowPublished = true
			continue
		case "--base":
			destination = &options.Base
		case "--head":
			destination = &options.Head
		case "--branch":
			destination = &options.Branch
		default:
			kind := "unexpected positional argument"
			if strings.HasPrefix(argument, "-") {
				kind = "unknown option"
			}
			return Options{}, true, fmt.Errorf("%s %q\nUsage: %s%s", kind, argument, command, squashArguments)
		}

		var value string
		value, rest = nextSquashWord(rest)
		if value == "" || strings.HasPrefix(value, "-") {
			return Options{}, true, fmt.Errorf("missing value for %s\nUsage: %s%s", argument, command, squashArguments)
		}
		*destination = value
	}
}

func nextSquashWord(text string) (word, rest string) {
	text = strings.TrimLeftFunc(text, unicode.IsSpace)
	if boundary := strings.IndexFunc(text, unicode.IsSpace); boundary >= 0 {
		return text[:boundary], text[boundary:]
	}
	return text, ""
}
