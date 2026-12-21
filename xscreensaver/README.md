# xscreensaver

`xscreensaver` is `~/.xscreensaver`: a blank screen after 10 minutes, no
lock.

On the hosts in `galaxy_hosts`, at the top of `install.sh`, the screen
saver is galaxy instead: `hammer`, `mouse`, `sati` and `vishnu`. There
`install.sh` writes the same file with three changes: `mode: one`,
`selected:` set to galaxy's position in the programs list, and galaxy's
entry replaced with `galaxy_command`, which is next to `galaxy_hosts`.
Names are matched without the domain, ignoring case.

`./install.sh xscreensaver` always copies it, even when the rest is
linked: the file depends on the host, and `xscreensaver-settings`
rewrites it in full whenever a setting is changed. Copy changes worth
keeping back here from a host that isn't on the list, so the galaxy
settings don't become everyone's.
