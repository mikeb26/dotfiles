# x11

`xsessionrc` runs once at X session start, as `~/.xsessionrc`: the
desktop's scale (see the top README), mouse speed, trackball middle
button, Caps Lock as Ctrl, and autocutsel, which keeps the selection
and the clipboard the same (one clipboard for every program; it needs
the `autocutsel` package from `packages.sh`). The catch: any selection
replaces the clipboard, including the select-all when you click a
browser's address bar.

`Xresources` sets the X pointer (Adwaita), font smoothing, and
Ghostty's font and colors for xterm. The display manager merges it at
login; `xrdb -merge ~/.Xresources` applies it at once.

Install both with `./install.sh x11` at the top of the repository.

Re-run `xsessionrc` by hand after plugging in a mouse with `xmouse` (or
`xi`), which the bash config defines.
