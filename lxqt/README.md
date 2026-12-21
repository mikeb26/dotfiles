# lxqt

Each `*.conf` here lists only what differs from LXQt's defaults for the
file of the same name in `~/.config/lxqt`:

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
For each file it builds Debian's default, `/usr/share/lxqt/NAME` merged
with `/etc/xdg/lxqt/NAME`, applies the changes listed here, and writes
the result. Every other file in `~/.config/lxqt`, such as remembered
window sizes, moves to the backup directory. Log out and back in
afterwards. When xfwm4 is not installed, the `window_manager=` line is
skipped so LXQt keeps its own choice.

What is changed:

- `session.conf`: xfwm4 as the window manager, Ghostty as `TERM`, and
  an Adwaita pointer.
- `panel.conf`: the quick launch holds VMware, Emacs and a Ghostty tab;
  no show-desktop, keyboard-layout or leave buttons.
- `globalkeyshortcuts.conf`: Ctrl+Alt+T opens a Ghostty tab, Ctrl+Alt+L
  locks the screen.
- `lxqt-powermanagement.conf`: no battery or lid handling; idle
  handling on.
- `filedialog.conf`: detailed view, thumbnails, folders first.
- `lxqt.conf`: Ghostty's look for LXQt and every Qt program: the dark
  panel theme, Papirus-Dark icons, an Ayu palette with ice-blue
  selection, and JetBrowns Mono 12. Debian already uses the Fusion
  style, which follows the palette.

To compare a file with what is installed, merge it the same way
`install.sh` does with `./install.sh -n lxqt`; it reports each file it
would rewrite.
