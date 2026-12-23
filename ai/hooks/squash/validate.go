package squash

import "errors"

// Validate checks a squash request and records the pinned revisions for Begin.
func Validate(cwd string, o Options) (string, error) {
	if cwd == "" {
		return "", errors.New("squash validation requires a working directory")
	}
	s, err := capture(cwd, o.Branch)
	if err != nil {
		return "", err
	}
	base, originMain, err := resolve(s, o)
	if err != nil {
		return "", err
	}
	if err := checkRange(s.Root, base, s.Head, originMain, o.AllowPublished); err != nil {
		return "", err
	}
	if err := recheckCheckout(Run{Snapshot: s}, s.Head); err != nil {
		return "", err
	}
	r, err := newRun(s, base)
	if err != nil {
		return "", err
	}
	return r.ID, nil
}
