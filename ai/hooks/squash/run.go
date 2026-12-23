package squash

import (
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strings"
)

const runIDBytes = 16
const runRecordsDir = "dotfiles-squash"

func newRun(s Snapshot, base string) (Run, error) {
	var random [runIDBytes]byte
	if _, err := rand.Read(random[:]); err != nil {
		return Run{}, fmt.Errorf("generate squash run ID: %w", err)
	}
	r := Run{Snapshot: s, ID: hex.EncodeToString(random[:]), Base: base}
	if err := saveRun(r); err != nil {
		return Run{}, err
	}
	return r, nil
}

func loadRun(dir, id string) (Run, error) {
	if !validRunID(id) {
		return Run{}, fmt.Errorf("invalid squash run ID %q", id)
	}
	if dir == "" {
		return Run{}, errors.New("squash run requires the original worktree directory")
	}
	root, err := git(dir, "rev-parse", "--show-toplevel")
	if err != nil {
		return Run{}, fmt.Errorf("find squash run worktree: %w", err)
	}
	gitDir, err := git(dir, "rev-parse", "--absolute-git-dir")
	if err != nil {
		return Run{}, fmt.Errorf("find squash run Git directory: %w", err)
	}
	path, err := runRecordPath(gitDir, id)
	if err != nil {
		return Run{}, err
	}
	if err := checkRunDirectory(filepath.Dir(path)); err != nil {
		return Run{}, err
	}
	info, err := os.Lstat(path)
	if err != nil {
		return Run{}, fmt.Errorf("find squash run %q: %w", id, err)
	}
	if !info.Mode().IsRegular() || info.Mode().Perm()&0077 != 0 {
		return Run{}, fmt.Errorf("squash run %q must be a private regular file", id)
	}
	data, err := os.ReadFile(path)
	if err != nil {
		return Run{}, fmt.Errorf("read squash run %q: %w", id, err)
	}
	var r Run
	if err := json.Unmarshal(data, &r); err != nil {
		return Run{}, fmt.Errorf("decode squash run %q: %w", id, err)
	}
	if r.ID != id || r.Root != root || r.GitDir != gitDir {
		return Run{}, fmt.Errorf("squash run %q does not match the requested run and worktree %q", id, root)
	}
	if err := validateRun(r); err != nil {
		return Run{}, err
	}
	return r, nil
}

func saveRun(r Run) error {
	path, err := runRecordPath(r.GitDir, r.ID)
	if err != nil {
		return err
	}
	if err := validateRun(r); err != nil {
		return err
	}
	data, err := json.Marshal(r)
	if err != nil {
		return fmt.Errorf("encode squash run %q: %w", r.ID, err)
	}

	dir := filepath.Dir(path)
	if err := os.Mkdir(dir, 0700); err != nil && !errors.Is(err, os.ErrExist) {
		return fmt.Errorf("create squash run directory: %w", err)
	}
	if err := checkRunDirectory(dir); err != nil {
		return err
	}
	tmp, err := os.CreateTemp(dir, ".run-*")
	if err != nil {
		return fmt.Errorf("create squash run temporary file: %w", err)
	}
	defer os.Remove(tmp.Name())
	_, writeErr := tmp.Write(data)
	if err := errors.Join(writeErr, tmp.Close()); err != nil {
		return fmt.Errorf("write squash run %q: %w", r.ID, err)
	}
	if err := os.Rename(tmp.Name(), path); err != nil {
		return fmt.Errorf("save squash run %q: %w", r.ID, err)
	}
	return nil
}

func removeRun(r Run) error {
	path, err := runRecordPath(r.GitDir, r.ID)
	if err != nil {
		return err
	}
	if err := checkRunDirectory(filepath.Dir(path)); err != nil {
		return err
	}
	if err := os.Remove(path); err != nil {
		return fmt.Errorf("remove squash run %q: %w", r.ID, err)
	}
	return nil
}

func runRecordPath(gitDir, id string) (string, error) {
	if !validRunID(id) {
		return "", fmt.Errorf("invalid squash run ID %q", id)
	}
	if !absoluteRunPath(gitDir) {
		return "", fmt.Errorf("squash run Git directory must be an absolute path: %q", gitDir)
	}
	return filepath.Join(gitDir, runRecordsDir, id+".json"), nil
}

func checkRunDirectory(dir string) error {
	info, err := os.Lstat(dir)
	if err != nil {
		return fmt.Errorf("find squash run directory: %w", err)
	}
	if !info.IsDir() || info.Mode().Perm()&0077 != 0 {
		return fmt.Errorf("squash run directory must be a private directory: %q", dir)
	}
	return nil
}

func validRunID(id string) bool {
	if len(id) != 2*runIDBytes || strings.ToLower(id) != id {
		return false
	}
	_, err := hex.DecodeString(id)
	return err == nil
}

func absoluteRunPath(path string) bool {
	return filepath.IsAbs(path) && filepath.Clean(path) == path && !strings.ContainsRune(path, 0)
}

func validateRun(r Run) error {
	if !absoluteRunPath(r.Root) {
		return fmt.Errorf("squash run root must be an absolute path: %q", r.Root)
	}
	if len(r.Head) != 40 && len(r.Head) != 64 {
		return errors.New("squash run head must be a full Git object ID")
	}
	for _, field := range []struct{ name, value string }{
		{"head", r.Head}, {"base", r.Base}, {"tree", r.Tree},
	} {
		_, err := hex.DecodeString(field.value)
		if err != nil || len(field.value) != len(r.Head) {
			return fmt.Errorf("squash run %s must be a full Git object ID", field.name)
		}
	}
	if r.Branch == "" || r.Branch == "HEAD" || strings.HasPrefix(r.Branch, "-") {
		return fmt.Errorf("invalid squash run branch %q", r.Branch)
	}
	if _, err := git(r.Root, "check-ref-format", "refs/heads/"+r.Branch); err != nil {
		return fmt.Errorf("invalid squash run branch %q: %w", r.Branch, err)
	}
	if r.Backup != "" || r.Worktree != "" {
		if r.Backup != "backup/squash-"+r.ID {
			return fmt.Errorf("invalid squash run backup branch %q", r.Backup)
		}
		if !absoluteRunPath(r.Worktree) || r.Worktree == r.Root || r.Worktree == r.GitDir {
			return fmt.Errorf("invalid squash run worktree path %q", r.Worktree)
		}
	}
	return nil
}
