# gdb

`gdbinit` lists the gdb settings that differ from the defaults:

- Command history saved in `~/.gdb_history`, one file for every project
  (gdb's default saves none), 10,000 entries without duplicates.
- Structs printed one field per line.
- No paging; the terminal has scrollback.
- Debug symbols for Debian's libraries downloaded from Debian's
  debuginfod server without asking each session. This sends the build
  IDs of the libraries being debugged to that server.
- Go's runtime helpers (goroutines, maps, slices) allowed to load from
  `/usr/local/go`, where Go from go.dev is installed.

Colors need nothing: gdb styles its output with the terminal's colors,
so Ghostty's. Disassembly stays in gdb's AT&T syntax.

`./install.sh gdb` installs it as `~/.config/gdb/gdbinit` and moves an
old `~/.gdbinit` to the backup directory, since gdb reads only the
first of the two it finds.
