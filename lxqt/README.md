# lxqt

Except for global shortcuts, each `*.conf` here lists only what differs
from LXQt's defaults for the file of the same name in `~/.config/lxqt`.

```
[Section]
key=value     set key
-key          remove key, so LXQt uses its built-in default
[-Section]    remove the whole section
# comment
```

`$HOME` and `$DATA_HOME` (`~/.local/share`, or `$XDG_DATA_HOME`) are
replaced when installing, and so is `$CURSOR_SIZE`: 24, or 48 at 2x.

`./install.sh lxqt` does not start from whatever is in `~/.config/lxqt`.
For files other than global shortcuts it builds Debian's default from
`/usr/share/lxqt/NAME` and `/etc/xdg/lxqt/NAME`, applies the changes
listed here, and writes the result. Every other file in `~/.config/lxqt`,
such as remembered window sizes, moves to the backup directory. Log out
and back in afterwards. When xfwm4 is not installed, the `window_manager=`
line is skipped so LXQt keeps its own choice.

What is changed:

- `session.conf`: xfwm4 as the window manager, Ghostty as `TERM`, and
  an Adwaita pointer.
- `lxqt-qlipper-autostart.desktop` overrides Debian's entry in
  `/etc/xdg/autostart` so Qlipper stays off at login.
- `notifications.conf` keeps pop-ups but turns off the history of
  missed notifications and its tray icon.
- `panel.conf` puts VMware, Emacs and a Ghostty tab in quick launch.
  It omits the show-desktop, keyboard-layout, removable media and
  leave buttons. The clock shows the date and time on one line,
  e.g. `Tue Dec 29 5:05pm`.
- `globalkeyshortcuts.conf` replaces the system shortcut list. Tap left
  Super (the Windows key) for the application menu. Ctrl+Alt+T opens a
  Ghostty tab, Ctrl+Alt+L locks the screen and Print Screen takes a
  screenshot. The Eject key runs `eject` directly. The brightness,
  display, volume and mute keys keep their usual actions. Ctrl+Alt+G
  and Ctrl+Alt+Shift+G control the layout below.
- `lxqt-powermanagement.conf`: no battery or lid handling; idle
  handling on.
- `filedialog.conf`: detailed view, thumbnails, folders first.
- `lxqt.conf`: Ghostty's look for LXQt and every Qt program: the dark
  panel theme, Papirus-Dark icons, an Ayu palette with ice-blue
  selection, and JetBrowns Mono 12. Debian already uses the Fusion
  style, which follows the palette.

The panel and runner register shortcuts at login. To turn one off, keep
its `path` and set `Enabled=false`, or LXQt will restore its default.
Run `lxqt-config-globalkeyshortcuts` to see the list. The window manager
has its own bindings. Installing both the LXQt and [xfwm4](../xfwm4/)
configs frees Ctrl+F1 through Ctrl+F12 and Ctrl+Alt+D for applications.

To compare a file with what is installed, merge it the same way
`install.sh` does with `./install.sh -n lxqt`; it reports each file it
would rewrite.

## Emacs and Ghostty side by side

Press **Ctrl+Alt+G** to put Emacs on the left and Ghostty on the right.
This starts either application if needed, reuses the frontmost Ghostty
window and gives it keyboard focus. If the pointer is outside Ghostty's
half, it moves there too. Pressing the shortcut again returns to the
same terminal.

Press **Ctrl+Alt+Shift+G** to maximize Ghostty and bring back the right
Emacs frame with its buffers and splits. The application you were using
stays in front. With focus following the mouse, point left before
restoring to see both Emacs frames, or right to see the terminal.

`./install.sh lxqt emacs ghostty` installs the helper as
`~/.local/bin/emacs-ghostty` and the matching application settings.
It uses `wmctrl` and `xprop` on X11. Start a fresh desktop session and
Emacs after installing.
