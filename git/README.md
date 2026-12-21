# git

```
config     shared git settings, aliases and colors
tkdiffrc   tkdiff, the difftool behind `git d`: Ghostty's colors and font,
           focus follows the mouse, opens maximized (with wmctrl)
histdiff   tkdiff's diff command: git's histogram matching in diff's format
```

## Install

`./install.sh` at the top of the repository does this, by copying or
linking, and backs up what it replaces. By hand:

Copy or link the files:

```bash
mkdir -p ~/.config/git
cp git/config ~/.config/git/config
cp git/tkdiffrc ~/.tkdiffrc
mkdir -p ~/bin && cp git/histdiff ~/bin/
touch ~/.gitconfig
```

Git reads `~/.config/git/config`, then `~/.gitconfig`, so the second
holds this machine's settings and overrides the shared ones:

```ini
[user]
	signingkey = ...
[commit]
	gpgsign = true
```

Without those lines, commits on that machine are not signed.

Keep `~/.gitconfig` in place, even empty: `git config --global` writes to
it when it exists, and to the shared file when it doesn't.

tkdiff's Save Preferences rewrites `~/.tkdiffrc`; copy it back here to
keep the change.

tkdiff finds `histdiff` on PATH; the bash config adds `~/bin`. To go
back to plain diff, set `define diffcmd {diff}` in `~/.tkdiffrc`.
