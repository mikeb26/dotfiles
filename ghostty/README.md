# ghostty

```
config.ghostty       font, window, Ayu theme darkened with IR Black colors,
                     focus follows the mouse between splits
tab-style.css        larger tab labels in the GTK tab bar
ghostty-tab.desktop  desktop launcher that opens a new tab
```

This look is the base for the whole desktop; see "Look and feel" in the
README at the top of the repository.

## Keyboard shortcuts

F1 cycles through splits in the current tab. F2 cycles through tabs.
F3 splits below and F4 splits to the right. Both focus the new terminal,
just as [Emacs](../emacs/#windows-and-frames) selects the new window.
Moving the mouse into a split focuses it.

With only one split, F1 goes to the terminal program. With only one tab,
F2 does too. Ghostty handles F3 and F4 even when running `emacs -nw`.
Use `C-x 2` and `C-x 3` to split inside terminal Emacs.

[LXQt](../lxqt/) opens a tab with Ctrl+Alt+T. Ctrl+Tab and Ctrl+Shift+Tab
still cycle through tabs. Alt+F4 closes the window.

Press Ctrl+Shift+P for the default command palette. It includes window
and tab commands, font size controls, screen exports, the inspector and
the config editor. Ctrl+Shift+, reloads the config.

Run `bash tests/ghostty.bash` from the repository root to compare the
shortcuts with Ghostty's defaults. Apart from direct tab jumps, every
removed action still has a shortcut or a command palette entry.

## Install

`./install.sh` at the top of the repository installs these, by copying
or linking. By hand:

```bash
mkdir -p ~/.config/ghostty ~/.local/share/applications
cp ghostty/config.ghostty ghostty/tab-style.css ~/.config/ghostty/
cp ghostty/ghostty-tab.desktop ~/.local/share/applications/
```
