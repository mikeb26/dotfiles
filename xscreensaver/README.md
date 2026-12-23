# xscreensaver

`xscreensaver` is `~/.xscreensaver`: a blank screen after 10 minutes, no
lock.

On [root hosts](../README.md#root-hosts), the screen
saver is galaxy instead: `hammer`, `mouse`, `sati` and `vishnu`. There
`install.sh` writes the same file with three changes: `mode: one`,
`selected:` set to galaxy's position in the programs list, and galaxy's
entry replaced with `galaxy_command`, defined in `install.sh`.
Names are matched without the domain, ignoring case.

`./install.sh xscreensaver` always copies it, even when the rest is
linked: the file depends on the host, and `xscreensaver-settings`
rewrites it in full whenever a setting is changed. Copy changes worth
keeping back here from a host that isn't on the list, so the galaxy
settings don't become everyone's.
