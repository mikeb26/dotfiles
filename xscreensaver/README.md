# xscreensaver

After ten minutes, [root hosts](../README.md#root-hosts) run Galaxy
and require a password immediately. Other hosts show a black screen
without locking.

`./install.sh xscreensaver` uses the checked-in file as the blank-screen
configuration. On root hosts it enables locking, sets `mode` to `one`,
sets `selected` to Galaxy's position in the programs list and replaces
that entry with `galaxy_command` from `install.sh`.

The installer always copies `~/.xscreensaver`, even in link mode.
`xscreensaver-settings` rewrites it in full whenever a setting changes.
Copy changes back here from a non-root host to keep the blank-screen
defaults.
