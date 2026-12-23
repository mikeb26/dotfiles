# x11

`~/.xsessionrc` sets the desktop scale (see the top README), mouse
speed and Caps Lock as Ctrl at X11 login.

On the Kensington Orbit with Scroll Ring (`047d:2048`) and Orbit Optical
(`047d:1022`), press left and right together for a middle click. Both
trackballs can be plugged in at once. After plugging one in, run
`xmouse` (or `xi`) in Bash to reapply the settings to all pointers.

The Orbit Optical uses a custom libinput curve when available. It
approximates adaptive speed 1 for small movements and adds up to 25%
more travel on fast rolls. To tune just the fast rolls, change
`boost=0.25` in `xsession_orbit_optical`. Older drivers keep the usual
speed setting.

Middle-click pastes the current selection (`PRIMARY`) in applications
that support it. At login, `~/.xsessionrc` starts `autocutsel` (from
`packages.sh`) to keep that text in sync with the clipboard (`CLIPBOARD`).
Selecting new text also replaces the clipboard, even when a browser
selects the whole address bar. These settings apply to X11 only.

`Xresources` sets the X pointer (Adwaita), font smoothing, and
Ghostty's font and colors for xterm. The display manager merges it at
login; `xrdb -merge ~/.Xresources` applies it at once.

Install both with `./install.sh x11` at the top of the repository.
