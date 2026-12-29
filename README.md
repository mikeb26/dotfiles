# dotfiles

Mike's configuration, one directory per program:

```
fonts/   JetBrowns Mono, the default font everywhere
bash/    ~/.bashrc and friends, split into bashrc.d/
ai/      Git commit instructions and the squash skill for Claude Code and Codex
claude/  Claude Code: settings, and opening in the agents view
codex/   Codex CLI settings
chatgpt/ ChatGPT Desktop settings
emacs/   ~/.emacs.d: early-init.el, init.el, init.d/
git/     git config, tkdiff and its histogram diff
gdb/     gdb: saved history, pretty structs, debug symbols, Go helpers
ghostty/ Ghostty terminal: font, colors, tabs
spotsh/  Spot Shell: Debian 13 on AWS EC2 Spot, instance types and price cap
htop/    htop: thread rows hidden, more meters, a Tree tab
btop/    btop, the graphing monitor: Ghostty's colors, 1 s refresh
gtk/     GTK look and settings that differ from the defaults
firefox/ user.js: fonts and dark style for web pages
vmware/  Workstation keyboard, graphics and auto-fit settings
kde/     kdeglobals: the same look for KDE programs
lxqt/    LXQt settings that differ from Debian's defaults
xfwm4/   xfwm4 window manager settings that differ from the defaults
x11/     ~/.xsessionrc and ~/.Xresources: mouse, keyboard, one clipboard,
         desktop scale
xscreensaver/ ~/.xscreensaver: locked Galaxy on root hosts, blank elsewhere
```

## Look and feel

Ghostty sets the look, and everything else follows it: JetBrowns Mono
12, Ayu dark with a darker background (#07080a), light text (#bfbdb6),
IR Black's greens, yellows and blues, and an ice-blue selection with
black text. Focus follows the mouse, a click raises, and the selection
and the clipboard are one.

```
Ghostty         ghostty/config.ghostty
Codex CLI       codex/themes/ghostty-ayu.tmTheme (code blocks and diffs)
ChatGPT Desktop chatgpt/config.toml (Ayu dark, Ghostty's colors and font)
Emacs           emacs/early-init.el (font), emacs/init.d/30-appearance.el
tkdiff          git/tkdiffrc
htop, btop      the terminal's colors, so Ghostty's
Qt and LXQt     lxqt/lxqt.conf (palette, font, icons), lxqt/session.conf (pointer)
GTK 2, 3 and 4  gtk/ (Firefox, LibreOffice, GNOME programs, Ghostty's tabs)
KDE             kde/kdeglobals
Window borders  xfwm4/theme (colors), xfwm4/settings (title font, focus)
Web pages       firefox/user.js
X programs      x11/Xresources; fonts/fontconfig.conf for any other program
Clipboard       x11/xsessionrc (autocutsel); Ghostty and Emacs on their own
```

Sizes are for a 1x screen, and `install.sh` asks for this machine's
scale: 1, or 2 for a 4K-class screen, where 12-point text is drawn the
size of 24. The answer is in `~/.config/desktop-scale`. `~/.xsessionrc`
reads it at login and has GTK and Qt programs double everything: text,
icons, panel and scrollbars. Programs that can't scale (Emacs's text,
tkdiff, xterm, GTK 2) get 24-point fonts instead. To change it, run
`./install.sh 1x lxqt xfwm4 x11` (or `2x`) and log out and back in.

## Root hosts

Both installers and Bash use the `root_hosts` list in
[`00-hosts.bash`](bash/bashrc.d/00-hosts.bash). They match the short
hostname exactly, ignoring case and the domain. For example,
`Hammer.example.org` matches `hammer`, while `hammer-deb13-vm` is a
separate host.

On root hosts, `packages.sh` skips Claude Code, Codex CLI and ChatGPT
Desktop. `install.sh` omits them from the menu and refuses an explicit
request for any of them before making changes. This also keeps their
hooks, skills, settings and Bash helpers out of the install. Existing
clients stay in place. Emacs includes gptel on every host, and Bash
loads BashGPT completion wherever its script is installed.

XScreenSaver starts after ten minutes. Root hosts run Galaxy and require
a password to unlock. All other hosts show a black screen without locking.

## Packages

```bash
./packages.sh
```

It lists the Debian 13 packages these configs rely on that are missing,
and asks before installing them with sudo. Firefox and Dropbox come
from Mozilla's and Dropbox's own APT repositories, which it adds after
checking their signing keys; Mozilla's Firefox replaces Debian's
firefox-esr. Ghostty is not in Debian 13; it offers
the community package that Ghostty's install page points to. Claude Code
and Codex CLI use their own installers, both into `~/.local/bin` without
sudo. ChatGPT Desktop comes from OpenAI's Debian package, which adds its
APT repository for updates.

AWS CLI v2 comes from [AWS's installer](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html),
which checks the download's PGP signature and installs for all users in
`/usr/local/aws-cli`. The script keeps an existing installation there;
update it with `sudo aws update`. It asks separately before removing
Debian's awscli package.

The script offers to install the latest stable [Go toolchain](https://go.dev/dl/)
in `/usr/local/go` and checks the download's SHA-256 before installing.
It keeps an existing installation there. Once `go version` succeeds, it
offers to install the latest `gopls` in `~/go/bin` with that toolchain,
including after a Go upgrade. It asks separately before removing Debian's
Go toolchain packages so `/usr/bin/go` won't take precedence in Bash.

On amd64, the script also checks the latest GitHub releases of
[spotsh](https://github.com/mikeb26/spotsh/releases/latest) (including
`microvm-ssh-proxy`), [chesstools](https://github.com/mikeb26/chesstools/releases/latest)
(`ct`) and [bashgpt](https://github.com/mikeb26/bashgpt/releases/latest).
It asks before installing or updating each project in `~/bin` and checks
each download against GitHub's SHA-256. Run `bashgpt config` once to set
the API key and install the completion script that Bash loads.

On amd64 and arm64, it offers to install or update the latest
[Pulumi](https://www.pulumi.com/docs/install/) CLI in `~/.pulumi/bin`,
which Bash adds to `PATH`. It checks the archive against GitHub's SHA-256
before replacing an existing installation.

It also saves the kernel settings in `bash/bashrc.d/75-sysctl.bash` to
`/etc/sysctl.d/local.conf` and applies them with sudo, and asks first.

It offers to switch the kernel from Debian's default voluntary preemption
to `preempt=full`, both now and at every boot, through GRUB and
`/etc/default/grub.d/preempt.cfg`. To see the mode in use, run
`sudo cat /sys/kernel/debug/sched/preempt`; it is in parentheses.

On the hosts in `tsc_hosts` in `packages.sh` (only `hammer` for now), it
offers to boot with `tsc=reliable clocksource=tsc`, through GRUB and
`/etc/default/grub.d/tsc.cfg`. This takes effect at the next reboot. To
see the clocksource in use, run
`cat /sys/devices/system/clocksource/clocksource0/current_clocksource`.

`./packages.sh -n` only lists.

## Install

```bash
./install.sh
```

It asks whether to copy the files or symlink them to this repository,
then which directories to install. Run `./install.sh -n` first to see
what it would do. `./install.sh link bash git` skips the questions.

It only changes your home directory and never needs sudo; `packages.sh`
does everything that does.

Whatever it replaces moves to `~/.dotfiles-backup/<time>/`; running it
again changes nothing that is already installed the same way.
Per-machine files stay put: bash `NN-local*.bash`, emacs
`90-local-*.el`, and `~/.gitconfig`, which keeps this machine's signing
key and safe directories. Secrets go in `~/.bash_creds` and
`~/.aws/credentials`, never in this repository.

Edits to symlinked files in your home directory show up in the
repository's `git diff`. With copies, the repository is only needed
when you install or update.

`./install.sh link bash codex chatgpt` sets up the Codex command center
in Bash, links `~/.codex/AGENTS.md`, and merges both programs' preferences
into `~/.codex/config.toml`. That file stays local in both modes. See
[codex](codex/) and [chatgpt](chatgpt/) for what each part sets.

Selecting `claude` or `codex` also installs the shared squash skill
and builds its hook with Go 1.23 or later. See the
[shared AI guide](ai/) for setup, usage and recovery.

On a VMware Workstation host, `./install.sh copy vmware` installs the
[keyboard and display settings](vmware/). Both install modes keep
`~/.vmware/config` and `~/.vmware/preferences` as local files and
preserve other settings. Rerun the installer to reapply them.

## License

MIT; see `LICENSE`. The JetBrowns Mono fonts are under the SIL Open
Font License; see `fonts/JetBrownsMono/OFL.txt`.
