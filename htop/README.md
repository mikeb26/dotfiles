# htop

`htoprc` lists only the settings that differ from htop 3.4's defaults;
htop fills in the rest:

- Thread rows hidden, so a Go program is one row (`H` shows them).
- The program's name highlighted in its path; other users' processes
  dimmed.
- CPU bars split into user, system, I/O wait and so on, 2 CPUs per row.
- More header meters: hostname, ZFS ARC size and compression, disk and
  network rates, and pressure stall (how long work waits for CPU, I/O
  and memory).
- A Tree tab next to Main and I/O.
- Colors: htop's default scheme, which uses the terminal's colors, so
  Ghostty's.

`./install.sh htop` copies it to `~/.config/htop/htoprc`, even when the
rest is linked: htop rewrites that file, in full, whenever a setting is
changed in its Setup screen (F2), which would replace a link. Copy
changes worth keeping back here, keeping only the lines that differ
from the defaults.
