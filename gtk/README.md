# gtk

Ghostty's look for GTK programs (Firefox, LibreOffice, GNOME programs,
Emacs's menus, Ghostty's own tab bar):

```
gtkrc-2.0            GTK 2: Adwaita-dark, JetBrowns Mono 12, Papirus-Dark
gtkrc-2.0-2x         GTK 2 at 2x, which it can't do itself: size 24, big icons
gtk-3.0/settings.ini GTK 3: the same
gtk-3.0/gtk.css      GTK 3: Ayu backgrounds, ice-blue selection, link colors
gtk-4.0/settings.ini GTK 4: dark, JetBrowns Mono 12, Papirus-Dark, pointer
gtk-4.0/gtk.css      GTK 4 and libadwaita: the same colors as named colors
gsettings            settings kept in gsettings rather than files
```

`gsettings` lists the settings that differ from the defaults:

- GTK 3 file dialogs list folders before files (GTK 4 does by default).
- `org.gnome.desktop.interface`: dark, JetBrowns Mono 12, Papirus-Dark.
  libadwaita programs take dark mode from here through
  the desktop portal.

`./install.sh gtk` installs the files, then resets every key of the
schemas named in `gsettings` to its default and applies the listed
values. It goes through `gsettings`, so it works with either the dconf
or the keyfile backend, and it reports only the keys it changes. It
also backs up and removes `~/.config/gtk-2.0/gtkfilechooser.ini`, whose
settings were all GTK 2's defaults apart from the dialog's last size
and position.

LXQt's appearance settings can also write GTK's settings ("Set GTK
themes"); leave that off, or it overwrites these files.

To see which keys differ from the defaults on this machine:

```bash
diff <(GSETTINGS_BACKEND=memory gsettings list-recursively org.gnome.desktop.interface) \
     <(gsettings list-recursively org.gnome.desktop.interface)
```
