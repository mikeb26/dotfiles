# ghostty

```
config.ghostty       font, window, Ayu theme darkened with IR Black colors,
                     focus follows the mouse between splits
tab-style.css        larger tab labels in the GTK tab bar
ghostty-tab.desktop  desktop launcher that opens a new tab
```

This look is the base for the whole desktop; see "Look and feel" in the
README at the top of the repository.

## Install

`./install.sh` at the top of the repository installs these, by copying
or linking. By hand:

```bash
mkdir -p ~/.config/ghostty ~/.local/share/applications
cp ghostty/config.ghostty ghostty/tab-style.css ~/.config/ghostty/
cp ghostty/ghostty-tab.desktop ~/.local/share/applications/
```
