# firefox

This is for Mozilla's own Firefox package, which `packages.sh` installs
from Mozilla's APT repository in place of Debian's firefox-esr.

Firefox's window follows the GTK settings in `gtk/`: dark, JetBrowns
Mono 12. `user.js` does the rest for web pages: JetBrowns Mono at 12
points for pages that don't choose a font, and the dark style for
pages that have one.

`./install.sh firefox` puts `user.js` in every Firefox profile listed in
`profiles.ini` under `~/.config/mozilla/firefox` or `~/.mozilla/firefox`.
Firefox applies it at each start, so a font changed in Settings goes
back at the next start; change it here instead. Start Firefox once
before installing, so its profile exists.
