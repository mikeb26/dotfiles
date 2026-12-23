package main

import (
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"

	"dotfiles/ai/hooks/squash"
)

func main() {
	if err := run(os.Args[1:], os.Stdin, os.Stdout); err != nil {
		fmt.Fprintln(os.Stderr, "ai-squash-skill-hook:", err)
		os.Exit(1)
	}
}

func run(args []string, in io.Reader, out io.Writer) error {
	switch {
	case len(args) == 1 && args[0] == "hook":
		return squash.HandleHook(in, out, squash.Validate)
	case len(args) == 2 && args[0] == "begin":
		r, err := squash.Begin(".", args[1])
		if err != nil {
			return err
		}
		return json.NewEncoder(out).Encode(r)
	case len(args) == 2 && args[0] == "finish":
		tip, err := squash.Finish(".", args[1])
		if err != nil {
			return err
		}
		_, err = fmt.Fprintln(out, tip)
		return err
	case (len(args) == 2 || len(args) == 3) && args[0] == "config" && args[1] != "":
		current, err := os.ReadFile(args[1])
		if err != nil && !errors.Is(err, os.ErrNotExist) {
			return err
		}
		var prefs []byte
		if len(args) == 3 {
			prefs, err = os.ReadFile(args[2])
			if err != nil {
				return err
			}
		}
		merged, err := squash.MergeHooks(current, prefs)
		if err != nil {
			return err
		}
		_, err = out.Write(merged)
		return err
	default:
		return errors.New("usage: ai-squash-skill-hook hook | begin ID | finish ID | config DEST [PREFERENCES]")
	}
}
