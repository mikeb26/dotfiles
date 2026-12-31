# dotemacs

Mike's Emacs 30 configuration.

## Layout

```
early-init.el      frame font, size and bars, set before the first frame is drawn
init.el            package setup, then loads init.d/*.el in name order
init.d/
  10-general.el    behavior, clipboard, save-place, history
  20-editing.el    tabs, text mode, commit messages, C-w
  30-appearance.el theme, Ghostty colors, ligatures, mode line
  40-frames.el     two-frame startup, frame cap, emacsclient server
  50-keys.el       F-keys, scroll wheel
  60-go.el         go-mode, eglot, gopls
  61-cc.el         C, C++, C#, C skeletons
  62-infra.el      YAML/CloudFormation, Terraform, Dockerfiles
  70-ai.el         gptel: ChatGPT and Claude (keys in ~/.authinfo.gpg)
  90-local-*.el    per-machine settings, not checked in
emacs.bash         `emacs` shell function that reuses the running Emacs,
                   and an $EDITOR that waits
```

Each init.d file loads on its own, so an error in one shows up in
`*Warnings*` and the rest still load. Add a file by giving it a number
for where it should load; no change to init.el is needed.

## Windows and frames

F1 cycles through windows in the current frame. F2 switches frames.
As in [Ghostty](../ghostty/#keyboard-shortcuts), F3 opens a window below
the selected window and F4 opens one to its right. Both select the new
window with the same buffer and point. Moving the mouse into a window
selects it.

Use `C-x 2` or `C-x 3` to keep the original window selected. For keyboard
macros, `C-x (` starts recording, `C-x )` stops and `C-x e` plays it back.

## Clipboard

In `emacs -nw`, including over SSH, kills and copies go to the desktop
clipboard through Ghostty. Use `C-y` to yank from the Emacs kill ring
and Ctrl+Shift+V to paste from another app. This keeps Ghostty's
clipboard permission dialog from interrupting a kill or yank.

In graphical Emacs, `C-y` also picks up text copied in another app.
If a kill replaces that text, `C-y M-y` brings it back.

## Opening files from the shell

`emacs main.go go.mod README.md` shows `main.go` on the left with focus
and `go.mod` on the right. Use `C-x b` to switch to `README.md`, any
other files you passed, or `*Buffer List*`. Emacs builds that list when
you pass three or more files.

On startup, unused frames show `*scratch*`. If Emacs is already running,
`emacs main.go` leaves the right frame alone, and plain `emacs` brings
the current frame to the front. Existing window splits stay in place.
If you closed a frame, Emacs uses the remaining frame for the first file.

In the [LXQt side-by-side layout](../lxqt/#emacs-and-ghostty-side-by-side)
the right frame is hidden. Files opened from Ghostty use the left frame
and leave the hidden frame alone until Ctrl+Alt+Shift+G brings it back.

## Install

`./install.sh` at the top of the repository does this, by copying or
linking, and backs up what it replaces. By hand:

Nothing here depends on where the repository lives. Either copy the
files into `~/.emacs.d`:

```bash
cp -a emacs/. ~/.emacs.d/
```

or link `init.el` and `early-init.el` from `~/.emacs.d` to this
directory (init.el finds `init.d/` beside its real file). Emacs reads
`~/.emacs` in preference to `~/.emacs.d/init.el`, so move any `~/.emacs`
out of the way first.

Then:

1. Add the `emacs` shell function to `~/.bashrc`, so running
   `emacs FILE` from a terminal reuses the running Emacs. Point it at
   wherever `emacs.bash` ended up, for example:

   ```bash
   . ~/.emacs.d/emacs.bash
   ```

   Run as a program, `emacs.bash` is also an `$EDITOR` for git and
   friends: it opens the file in the running Emacs and waits until you
   finish with `C-x #`, or runs `emacs -nw` in the terminal when there
   is no running Emacs or no display. The bash config in this
   repository sets both up.

2. Run `./packages.sh` from the repository root to install gopls and
   rebuild it after each Go upgrade. To do that by hand with your newest
   Go toolchain, override the Bash config's vendor mode for this command.

   ```bash
   go install -mod=mod golang.org/x/tools/gopls@latest
   ```

On first start Emacs installs its packages (doom-themes, ligature, go-mode,
yaml-mode, terraform-mode, dockerfile-mode, gptel) from the package archives.

For gptel, put API keys in `~/.authinfo.gpg`, never in this repository:

```
machine api.openai.com login apikey password sk-...
machine api.anthropic.com login apikey password sk-ant-...
```
