# kde

`kdeglobals` gives KDE programs Ghostty's look: an "Ayu" color scheme
(Ayu dark backgrounds, light text, ice-blue selection with black text),
JetBrowns Mono 12 and Papirus-Dark icons. No KDE programs are installed
yet; this is so the ones installed later match.

`./install.sh kde` installs it as `~/.config/kdeglobals` and as
`~/.local/share/color-schemes/Ayu.colors`. KDE programs write their own
settings into `kdeglobals` too; with a linked install those changes show
up in `git diff`.
