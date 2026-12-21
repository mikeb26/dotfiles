# btop

btop replaces ksysguard: live graphs of every CPU, memory and swap,
each disk's reads and writes, and network traffic, above a process list
with a tree view. It adapts to each machine's CPUs, disks and network
devices on its own, and counts the ZFS ARC as cache by default.

`btop.conf` lists only the settings that differ from btop's defaults;
btop fills in the rest:

- The TTY theme, which uses the terminal's 16 colors, so it gets
  Ghostty's palette, background and font.
- A refresh every second instead of every 2.

`./install.sh btop` copies it to `~/.config/btop/btop.conf`, even when
the rest is linked: btop rewrites that file, in full, when it exits.
Copy changes worth keeping back here, keeping only the lines that differ
from the defaults.
