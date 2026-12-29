#!/bin/bash
# packages.sh: install the Debian 13 packages the configs in this
# repository rely on, plus Ghostty, AWS CLI v2, Claude Code, Codex CLI,
# ChatGPT Desktop and the GitHub releases of spotsh, chesstools, bashgpt
# and Pulumi.
# Firefox and Dropbox come from Mozilla's and Dropbox's own APT
# repositories; Mozilla's Firefox replaces Debian's firefox-esr.
# The Go toolchain from go.dev installs in /usr/local/go and builds
# gopls for Emacs in ~/go/bin.
# It also saves the kernel settings bash/bashrc.d/75-sysctl.bash wants,
# and boots the kernel with full preemption. Hosts in tsc_hosts also boot
# with the TSC forced as the clocksource.
# Root hosts skip Claude Code, Codex CLI, ChatGPT Desktop and their
# dedicated dependencies.
#
#   ./packages.sh [-n]
#
# It asks before each change that needs sudo: adding the Mozilla and
# Dropbox repositories and removing Debian's Firefox, installing the missing
# packages, saving kernel settings in /etc/sysctl.d, setting the kernel's
# preemption mode and clocksource in /etc/default/grub.d, installing
# Ghostty, AWS CLI v2, ChatGPT Desktop and Go, and removing Debian's awscli
# and Go toolchain. It also asks before installing Claude Code, Codex CLI,
# gopls and the GitHub releases in your home directory.
# -n only shows what it would do.
#
# Firefox keeps its profiles in your home directory, so removing
# firefox-esr loses no bookmarks; run ./install.sh firefox after the
# first start of Mozilla's Firefox, which may make a new profile.
#
# The dropbox package is only a launcher: run `dropbox start -i` once to
# download Dropbox itself into ~/.dropbox-dist, and sign in.
#
# Not here: per-machine tools such as zfsutils-linux and mdadm.

set -euo pipefail

repo_dir=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")
# shellcheck source=bash/bashrc.d/00-hosts.bash
. "$repo_dir/bash/bashrc.d/00-hosts.bash"

# Each line: a package, then what needs it.
packages='
bash-completion     bash: completion
bc                  bash: sysinfo banner arithmetic
sysstat             bash: sysinfo banner CPU use (mpstat)
lm-sensors          bash: sysinfo banner CPU temperature
curl                bash: sysinfo weather and public IP; program installers
jq                  Go and GitHub release downloads
tmux                bash: tmux, screen and byobu
unzip               AWS CLI installer
groff-base          AWS CLI: aws help
openssh-client      spotsh: ssh and scp
freerdp3-x11        bash: rd
mpv                 bash: rip
xdg-utils           bash: pdf, lockscr; LXQt
okular              bash: pdf (set as the PDF reader with xdg-mime)
emacs               emacs
htop                htop
btop                btop
git                 git
gnupg               git: signed commits
less                git: pager
tkcvs               git: tkdiff
gdb                 gdb
wmctrl              git and lxqt: maximize tkdiff and place Ghostty beside Emacs
fontconfig          fonts: JetBrowns Mono as the default font
libglib2.0-bin      gtk: gsettings
gnome-themes-extra  gtk: Adwaita-dark for GTK 2 and 3
papirus-icon-theme  gtk, lxqt, kde: Papirus-Dark icons
adwaita-icon-theme  gtk, lxqt, x11: the mouse pointer
firefox             firefox, from the Mozilla APT repository
lxqt                lxqt
screengrab          lxqt: Print Screen
eject               lxqt: Eject key
xfwm4               xfwm4
xfconf              xfwm4: xfconf-query
x11-xserver-utils   x11: xset, xrdb
x11-utils           lxqt: xprop for the Emacs and Ghostty layout
x11-xkb-utils       x11: setxkbmap, xkbcomp
xinput              x11: trackball and keyboard settings
autocutsel          x11: one clipboard
xscreensaver        xscreensaver
dropbox             bash: Dropbox status check, from the Dropbox APT repository
'
if [ -n "${FOOT_PEDAL_ID:-}" ]; then
    packages+='udev                x11: identify full keyboards with udevadm
xkbset              x11: keep keyboard left Ctrl separate from the foot pedal
'
fi
if is_root_host; then
    packages+='xscreensaver-data   xscreensaver: galaxy'
else
    packages+='python3-tomlkit     codex, chatgpt: preferences in ~/.codex/config.toml'
fi

dry_run=
case ${1:-} in
    -n) dry_run=1 ;;
    '') ;;
    *) echo "Usage: $0 [-n]" >&2; exit 2 ;;
esac

# installed PACKAGE: true if PACKAGE is installed
installed()
{
    dpkg-query -W -f '${Status}' "$1" 2>/dev/null | grep -q 'install ok installed'
}

# add_repo NAME KEY_URL FINGERPRINT KEY SOURCE TEXT [PIN PINTEXT]: add
# an APT repository. Download its signing key from KEY_URL and install it
# at KEY only if its fingerprint is FINGERPRINT, write TEXT to the source
# file SOURCE, and PINTEXT to the preferences file PIN, if given.
add_repo()
{
    local name=$1 key_url=$2 fingerprint=$3 key=$4 source=$5 text=$6
    local pin=${7:-} pintext=${8:-} tmp gnupg fpr
    command -v curl >/dev/null && command -v gpg >/dev/null ||
        sudo apt-get install curl gnupg
    tmp=$(mktemp)
    gnupg=$(mktemp -d)     # so checking the key leaves ~/.gnupg alone
    curl -fsSL "$key_url" -o "$tmp"
    fpr=$(gpg --homedir "$gnupg" --show-keys --with-colons "$tmp" 2>/dev/null |
          awk -F: '$1 == "fpr" { print $10; exit }')
    rm -rf "$gnupg"
    if [ "$fpr" != "$fingerprint" ]; then
        echo "$name's key has fingerprint '$fpr', not $fingerprint: not added." >&2
        rm -f "$tmp"
        return 1
    fi
    sudo install -d -m 0755 "${key%/*}"
    sudo install -m 0644 "$tmp" "$key"
    rm -f "$tmp"
    printf '%s\n' "$text" | sudo tee "$source" >/dev/null
    if [ -n "$pin" ]; then
        printf '%s\n' "$pintext" | sudo tee "$pin" >/dev/null
    fi
}

# Mozilla's APT repository, as in "Install Firefox on Linux"
# (https://support.mozilla.org/kb/install-firefox-linux), with a pin that
# makes its packages win over Debian's.
mozilla_source=/etc/apt/sources.list.d/mozilla.sources
add_mozilla()
{
    add_repo Mozilla https://packages.mozilla.org/apt/repo-signing-key.gpg \
        35BAA0B33E9EB396F59CA838C0BA5CE6DC6315A3 \
        /etc/apt/keyrings/packages.mozilla.org.asc "$mozilla_source" \
        'Types: deb
URIs: https://packages.mozilla.org/apt
Suites: mozilla
Components: main
Signed-By: /etc/apt/keyrings/packages.mozilla.org.asc' \
        /etc/apt/preferences.d/mozilla \
        'Package: *
Pin: origin packages.mozilla.org
Pin-Priority: 1000'
}

# Dropbox's APT repository, set up exactly as the dropbox package's own
# install script does, so that script finds it in place and leaves it
# alone. Its key is the one served at
# https://linux.dropbox.com/fedora/rpm-public-key.asc.
dropbox_source=/etc/apt/sources.list.d/dropbox.list
add_dropbox()
{
    add_repo Dropbox https://linux.dropbox.com/fedora/rpm-public-key.asc \
        1C61A2656FB57B7E4DE0F4C1FC918B335044912E \
        /etc/apt/keyrings/dropbox.asc "$dropbox_source" \
        "deb [arch=i386,amd64 signed-by=/etc/apt/keyrings/dropbox.asc] http://linux.dropbox.com/debian $(. /etc/os-release && echo "$VERSION_CODENAME") main"
}

# mozilla_firefox: true if the installed firefox package is Mozilla's
mozilla_firefox()
{
    [ "$(dpkg-query -W -f '${Maintainer}' firefox 2>/dev/null)" = "Mozilla <release@mozilla.com>" ]
}

# has_source HOST: true if an APT source already names HOST, in any file.
# A repository set up by hand, or from an older version of its vendor's
# instructions, may use another file and key; adding a second entry
# with a different Signed-By would make APT refuse to read its sources.
has_source()
{
    local files=()
    [ -f /etc/apt/sources.list ] && files+=(/etc/apt/sources.list)
    shopt -s nullglob
    files+=(/etc/apt/sources.list.d/*.list /etc/apt/sources.list.d/*.sources)
    shopt -u nullglob
    [ ${#files[@]} -gt 0 ] &&
        grep -qsE "^[^#]*://$1(/|[[:space:]]|\$)" "${files[@]}"
}

# Repositories to add, and Debian's Firefox packages to remove:
# firefox-esr, and a firefox that is not Mozilla's
repos=()
[ -f "$mozilla_source" ] || has_source packages.mozilla.org || repos+=(mozilla)
[ -f "$dropbox_source" ] || has_source linux.dropbox.com || repos+=(dropbox)
old_firefox=()
installed firefox-esr && old_firefox+=(firefox-esr)
if installed firefox && ! mozilla_firefox; then
    old_firefox+=(firefox)
fi
steps=()
for repo in "${repos[@]}"; do
    steps+=("add the $repo APT repository")
done
[ ${#old_firefox[@]} -eq 0 ] || steps+=("remove ${old_firefox[*]}")
if [ ${#steps[@]} -eq 0 ]; then
    echo "The Mozilla and Dropbox repositories are set up."
else
    printf '  %s\n' "${steps[@]}"
    if [ -n "$dry_run" ]; then
        echo "Would make the changes above."
    else
        read -r -p "Make the changes above with sudo? [y/N] " answer
        if [[ $answer == [Yy]* ]]; then
            for repo in "${repos[@]}"; do
                "add_$repo"
            done
            [ ${#repos[@]} -eq 0 ] || sudo apt-get update
            [ ${#old_firefox[@]} -eq 0 ] || sudo apt-get remove "${old_firefox[@]}"
        fi
    fi
fi

missing=()
while read -r pkg why; do
    [ -n "$pkg" ] || continue
    if [ "$pkg" = firefox ]; then
        mozilla_firefox && continue
    else
        installed "$pkg" && continue
    fi
    missing+=("$pkg")
    printf '  %-20s %s\n' "$pkg" "$why"
done <<<"$packages"

if [ ${#missing[@]} -eq 0 ]; then
    echo "All Debian packages are installed."
elif [ -n "$dry_run" ]; then
    echo "Would install the ${#missing[@]} packages above."
else
    read -r -p "Install the ${#missing[@]} packages above with sudo apt-get? [y/N] " answer
    if [[ $answer == [Yy]* ]]; then
        sudo apt-get install "${missing[@]}"
    fi
fi

# setup_sysctl: save the kernel settings bash/bashrc.d/75-sysctl.bash
# wants in /etc/sysctl.d/local.conf, keeping the file's other lines, and
# put them in effect. The old file is kept in ~/.dotfiles-backup/<time>/.
setup_sysctl()
{
    local conf=/etc/sysctl.d/local.conf problems kind key val now tmp answer backup
    # shellcheck source=bash/bashrc.d/75-sysctl.bash
    . "$repo_dir/bash/bashrc.d/75-sysctl.bash"
    problems=$(__sysctl_problems)
    if [ -z "$problems" ]; then
        echo "The kernel settings are saved and in effect."
        return
    fi

    tmp=$(mktemp)
    [ -f "$conf" ] && cat "$conf" >"$tmp"
    while read -r kind key val now; do
        if [ "$kind" = saved ]; then
            echo "  add '$key = $val' to $conf"
            sed -i "/^-\{0,1\}${key//./\\.}[[:space:]]*=/d" "$tmp"
            echo "$key = $val" >>"$tmp"
        else
            echo "  change $key from ${now:-unset} to $val now"
        fi
    done <<<"$problems"

    if [ -n "$dry_run" ]; then
        echo "Would make the kernel settings changes above."
    else
        read -r -p "Make the kernel settings changes above with sudo? [y/N] " answer
        if [[ $answer == [Yy]* ]]; then
            if ! cmp -s "$tmp" "$conf"; then
                if [ -f "$conf" ]; then
                    backup=$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)/etc/sysctl.d
                    mkdir -p "$backup"
                    cp -p "$conf" "$backup/"
                    echo "Backed up $conf to $backup."
                fi
                sudo install -m 0644 "$tmp" "$conf"
            fi
            sudo sysctl -q --system
        fi
    fi
    rm -f "$tmp"
}

setup_sysctl

# setup_preempt: boot with preempt=full, where Debian's kernel defaults to
# voluntary preemption, and switch the running kernel too. The mode is not
# a sysctl, and debugfs forgets it at boot, so GRUB passes it to the kernel.
preempt_conf=/etc/default/grub.d/preempt.cfg
preempt_debugfs=/sys/kernel/debug/sched/preempt
update_grub=/usr/sbin/update-grub    # not in a user's PATH
setup_preempt()
{
    local answer
    # shellcheck disable=SC2016    # GRUB expands the variable
    local text='GRUB_CMDLINE_LINUX_DEFAULT="$GRUB_CMDLINE_LINUX_DEFAULT preempt=full"'

    if [ "$(cat "$preempt_conf" 2>/dev/null)" = "$text" ]; then
        echo "GRUB boots the kernel with preempt=full."
        return
    fi
    if [[ $(uname -v) != *PREEMPT_DYNAMIC* ]]; then
        echo "This kernel cannot change its preemption mode: skipping preempt=full."
        return
    fi
    if [ ! -x "$update_grub" ]; then
        echo "This machine has no update-grub: skipping preempt=full."
        return
    fi

    echo "  add preempt=full to the kernel command line in $preempt_conf"
    echo "  change the running kernel's preemption mode to full now"
    if [ -n "$dry_run" ]; then
        echo "Would make the preemption changes above."
        return
    fi
    read -r -p "Make the preemption changes above with sudo? [y/N] " answer
    [[ $answer == [Yy]* ]] || return 0

    sudo install -d -m 0755 "${preempt_conf%/*}"
    printf '%s\n' "$text" | sudo tee "$preempt_conf" >/dev/null
    if ! sudo "$update_grub"; then
        sudo rm -f "$preempt_conf"     # so the next run tries again
        echo "update-grub failed: preempt=full is not set." >&2
        return 1
    fi
    # Secure Boot's lockdown mode can forbid this write.
    echo full | sudo tee "$preempt_debugfs" >/dev/null ||
        echo "Could not switch the running kernel: reboot to use preempt=full." >&2
}

setup_preempt

# setup_tsc: boot the hosts below with the TSC forced as the clocksource.
# tsc=reliable turns off the kernel's checks that the TSC is stable, so list
# only machines whose TSC is known to be good. Names are lowercase short
# hostnames, matched like root_hosts in 00-hosts.bash.
tsc_hosts=(hammer)
tsc_conf=/etc/default/grub.d/tsc.cfg
setup_tsc()
{
    local answer params='tsc=reliable clocksource=tsc'
    local text="GRUB_CMDLINE_LINUX_DEFAULT=\"\$GRUB_CMDLINE_LINUX_DEFAULT $params\""

    [[ " ${tsc_hosts[*]} " == *" ${HOST,,} "* ]] || return 0
    if [ "$(cat "$tsc_conf" 2>/dev/null)" = "$text" ]; then
        echo "GRUB boots the kernel with $params."
        return
    fi
    if [ ! -x "$update_grub" ]; then
        echo "This machine has no update-grub: skipping $params."
        return
    fi

    echo "  add $params to the kernel command line in $tsc_conf"
    if [ -n "$dry_run" ]; then
        echo "Would make the clocksource change above."
        return
    fi
    read -r -p "Make the clocksource change above with sudo? [y/N] " answer
    [[ $answer == [Yy]* ]] || return 0

    sudo install -d -m 0755 "${tsc_conf%/*}"
    printf '%s\n' "$text" | sudo tee "$tsc_conf" >/dev/null
    if ! sudo "$update_grub"; then
        sudo rm -f "$tsc_conf"     # so the next run tries again
        echo "update-grub failed: $params is not set." >&2
        return 1
    fi
    echo "Reboot to use $params."
}

setup_tsc

# Ghostty: Debian 13 has no package. Ghostty's install page
# (https://ghostty.org/docs/install/binary) points to the community .deb
# from https://github.com/mkasberg/ghostty-ubuntu, which its install.sh
# picks for this Debian release and installs with dpkg.
ghostty_installer=https://raw.githubusercontent.com/mkasberg/ghostty-ubuntu/HEAD/install.sh
if command -v ghostty >/dev/null; then
    echo "Ghostty is installed."
elif [ -n "$dry_run" ]; then
    echo "Would install Ghostty with $ghostty_installer"
else
    read -r -p "Install Ghostty with $ghostty_installer? [y/N] " answer
    if [[ $answer == [Yy]* ]]; then
        bash -c "$(curl -fsSL "$ghostty_installer")"
    fi
fi

arch=$(dpkg --print-architecture)

# AWS CLI v2, for the AWS helpers in bash: AWS's own installer, for all
# users in /usr/local/aws-cli with links in /usr/local/bin
# (https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html).
# It checks the download's PGP signature. Update with `sudo aws update`.
aws_installer=https://awscli.amazonaws.com/v2/install.sh
aws_dir=/usr/local/aws-cli
setup_aws()
{
    local answer cmd
    if [ -x "$aws_dir/v2/current/bin/aws" ]; then
        echo "AWS CLI v2 is installed in $aws_dir."
        return
    elif [[ $arch != amd64 && $arch != arm64 ]]; then
        echo "Skipped AWS CLI v2: no installer for $arch."
        return
    elif [ -n "$dry_run" ]; then
        echo "Would install AWS CLI v2 for all users with sudo and $aws_installer"
        return
    fi
    for cmd in curl gpg unzip; do
        if ! command -v "$cmd" >/dev/null; then
            echo "Skipped AWS CLI v2 because the installer needs $cmd." >&2
            return
        fi
    done
    read -r -p "Install AWS CLI v2 for all users with sudo and $aws_installer? [y/N] " answer
    if [[ $answer == [Yy]* ]]; then
        curl -fsSL "$aws_installer" | sudo bash -s -- --system
    fi
}

# remove_old_aws: remove Debian's awscli, whether or not v2 is installed
remove_old_aws()
{
    local answer
    installed awscli || return 0
    if [ -n "$dry_run" ]; then
        echo "Would remove Debian's awscli package."
    else
        read -r -p "Remove Debian's awscli package with sudo apt-get? [y/N] " answer
        if [[ $answer == [Yy]* ]]; then
            sudo apt-get remove awscli
        fi
    fi
}

setup_aws
remove_old_aws

if is_root_host; then
    echo "Skipping AI clients on root host $HOST."
else
    # Claude Code: the native installer Anthropic recommends
    # (https://code.claude.com/docs/en/setup). It installs for this user only,
    # without sudo, as ~/.local/bin/claude, and Claude Code then updates itself.
    # A new install may not be in PATH until the next shell.
    claude_installer=https://claude.ai/install.sh
    if command -v claude >/dev/null || [ -x ~/.local/bin/claude ]; then
        echo "Claude Code is installed."
    elif [ -n "$dry_run" ]; then
        echo "Would install Claude Code with $claude_installer"
    else
        read -r -p "Install Claude Code with $claude_installer? [y/N] " answer
        if [[ $answer == [Yy]* ]]; then
            curl -fsSL "$claude_installer" | bash
        fi
    fi

    # Codex CLI: https://learn.chatgpt.com/docs/config-file/environment-variables
    # Give the installer the PATH that 10-env.bash sets once the directory
    # exists, so it won't append a second PATH setting to ~/.bashrc.
    codex_installer=https://chatgpt.com/codex/install.sh
    codex_bin=${CODEX_INSTALL_DIR:-$HOME/.local/bin}
    if command -v codex >/dev/null || [ -x "$codex_bin/codex" ]; then
        echo "Codex CLI is installed."
    elif [ -n "$dry_run" ]; then
        echo "Would install Codex CLI with $codex_installer"
    else
        read -r -p "Install Codex CLI with $codex_installer? [y/N] " answer
        if [[ $answer == [Yy]* ]]; then
            curl -fsSL "$codex_installer" | PATH="$PATH:$codex_bin" CODEX_NON_INTERACTIVE=1 sh
        fi
    fi

    # ChatGPT Desktop: the .deb adds OpenAI's signed APT repository for updates.
    # https://learn.chatgpt.com/docs/linux/linux-app
    chatgpt_deb=https://persistent.oaistatic.com/codex-app-prod/linux/deb/latest/chatgpt_${arch}.deb
    if installed chatgpt; then
        echo "ChatGPT Desktop is installed."
    elif [[ $arch != amd64 && $arch != arm64 ]]; then
        echo "Skipped ChatGPT Desktop: no .deb for $arch."
    elif [ -n "$dry_run" ]; then
        echo "Would install ChatGPT Desktop with sudo apt-get from $chatgpt_deb"
    else
        read -r -p "Install ChatGPT Desktop and its update repository with sudo apt-get from $chatgpt_deb? [y/N] " answer
        if [[ $answer == [Yy]* ]]; then
            (
                deb=$(mktemp --suffix=.deb)
                trap 'rm -f "$deb"' EXIT
                curl -fsSL "$chatgpt_deb" -o "$deb"
                chmod 644 "$deb"    # readable by APT's _apt user
                sudo apt-get install "$deb"
            )
        fi
    fi
fi

# Go: https://go.dev/doc/install. Pick the latest stable release and
# check the archive against the SHA-256 published with it.
install_go()
(
    local release file sha256 archive stage
    release=$(curl -fsSL 'https://go.dev/dl/?mode=json' |
        jq -r --arg arch "$1" '
            first(.[] | select(.stable)) | .files[] |
            select(.os == "linux" and .arch == $arch and .kind == "archive") |
            [.filename, .sha256] | @tsv')
    if [ -z "$release" ]; then
        echo "No stable Go archive for linux/$1 at https://go.dev/dl/." >&2
        return 1
    fi
    read -r file sha256 <<<"$release"
    archive=$(mktemp)
    trap 'rm -f "$archive"' EXIT
    curl -fsSL "https://go.dev/dl/$file" -o "$archive"
    printf '%s  %s\n' "$sha256" "$archive" | sha256sum -c -

    # Unpack a fresh tree. Never extract over an existing installation.
    stage=$(sudo mktemp -d /usr/local/.go.XXXXXXXX)
    trap 'rm -f "$archive"; sudo rm -rf "$stage"' EXIT
    sudo tar --no-same-owner -C "$stage" -xzf "$archive"
    sudo mv -T "$stage/go" /usr/local/go
)

# Emacs looks in ~/go/bin. Rebuild gopls after a Go upgrade so it
# understands the new language features (see emacs/README.md).
setup_gopls()
{
    local go=/usr/local/go/bin/go bin=$HOME/go/bin version answer
    if [ -x "$go" ] && [ -x "$bin/gopls" ]; then
        version=$(GOTOOLCHAIN=local "$go" env GOVERSION)
        if [ "$(GOTOOLCHAIN=local "$go" version "$bin/gopls" 2>/dev/null)" = "$bin/gopls: $version" ]; then
            echo "gopls is installed for $version."
            return
        fi
    fi

    if [ -n "$dry_run" ]; then
        echo "Would install the latest gopls in ~/go/bin with $go."
    else
        read -r -p "Install the latest gopls in ~/go/bin with $go? [y/N] " answer
        if [[ $answer == [Yy]* ]]; then
            # Override GOFLAGS=-mod=vendor from bash/bashrc.d/12-dev.bash.
            GOBIN="$bin" "$go" install -mod=mod golang.org/x/tools/gopls@latest
        fi
    fi
}

setup_go()
{
    local go_arch answer old_go
    if [ -x /usr/local/go/bin/go ]; then
        echo "Go is installed in /usr/local/go."
    elif [ -e /usr/local/go ] || [ -L /usr/local/go ]; then
        echo "Skipped Go because /usr/local/go already exists without a usable bin/go." >&2
        return
    else
        case $arch in
            amd64|arm64|riscv64|s390x) go_arch=$arch ;;
            i386) go_arch=386 ;;
            armhf) go_arch=armv6l ;;
            ppc64el) go_arch=ppc64le ;;
            *) echo "Skipped Go because $arch is unsupported."; return ;;
        esac
        if [ -n "$dry_run" ]; then
            echo "Would install the latest stable Go from https://go.dev/ in /usr/local/go."
        elif ! command -v curl >/dev/null || ! command -v jq >/dev/null; then
            echo "Skipped Go because the installer needs both curl and jq." >&2
            return
        else
            read -r -p "Install the latest stable Go from https://go.dev/ in /usr/local/go with sudo? [y/N] " answer
            [[ $answer == [Yy]* ]] || return 0
            install_go "$go_arch"
        fi
    fi

    [ -n "$dry_run" ] || GOTOOLCHAIN=local /usr/local/go/bin/go version
    setup_gopls

    # Debian's /usr/bin/go comes first in PATH. Match the toolchain's
    # source packages so we leave Go libraries and other tools alone.
    mapfile -t old_go < <(
        dpkg-query -W -f '${binary:Package} ${db:Status-Status} ${source:Package}\n' |
            awk '$2 == "installed" && $3 ~ /^golang-(defaults|[0-9]+\.[0-9]+)$/ { print $1 }'
    )
    [ ${#old_go[@]} -gt 0 ] || return 0
    if [ -n "$dry_run" ]; then
        echo "Would remove Debian Go packages (${old_go[*]})."
    else
        read -r -p "Remove Debian Go packages with sudo apt-get (${old_go[*]})? [y/N] " answer
        if [[ $answer == [Yy]* ]]; then
            sudo apt-get remove "${old_go[@]}"
        fi
    fi
}

setup_go

# setup_github_release PROJECT BINARY...: use one release for all of a
# project's binaries. The published Linux executables are for amd64.
setup_github_release()
(
    local project=$1 bin=$HOME/bin release tag name asset url digest answer stage
    local -A urls=() sums=()
    local updates=()
    shift
    if [ "$arch" != amd64 ]; then
        echo "Skipped $project because its Linux binaries require amd64 (this host is $arch)."
        return
    elif [ -n "$dry_run" ]; then
        echo "Would install or update $* in ~/bin from https://github.com/mikeb26/$project/releases/latest"
        return
    elif ! command -v curl >/dev/null || ! command -v jq >/dev/null; then
        echo "Skipped $project because the installer needs both curl and jq." >&2
        return
    fi

    release=$(curl -fsSL "https://api.github.com/repos/mikeb26/$project/releases/latest")
    tag=$(jq -er '.tag_name' <<<"$release")
    for name; do
        asset=$(jq -r --arg name "$name" '
            .assets[] | select(.name == $name) |
            [.browser_download_url, .digest] | @tsv' <<<"$release")
        read -r url digest <<<"$asset"
        if [[ $url != https://* || ! $digest =~ ^sha256:[0-9a-f]{64}$ ]]; then
            echo "Missing download or SHA-256 for $name in $project $tag." >&2
            return 1
        fi
        urls[$name]=$url
        sums[$name]=${digest#sha256:}
        if [ -f "$bin/$name" ] && [ -x "$bin/$name" ] &&
            printf '%s  %s\n' "${sums[$name]}" "$bin/$name" | sha256sum -c --status; then
            continue
        fi
        updates+=("$name")
    done
    if [ ${#updates[@]} -eq 0 ]; then
        echo "$project $tag is installed."
        return
    fi

    read -r -p "Install ${updates[*]} in ~/bin from mikeb26/$project $tag? [y/N] " answer
    [[ $answer == [Yy]* ]] || return 0
    mkdir -p "$bin"
    stage=$(mktemp -d "$bin/.$project.XXXXXXXX")
    trap 'rm -rf "$stage"' EXIT
    # Verify the whole set before replacing either spotsh or its helper.
    for name in "${updates[@]}"; do
        curl -fsSL "${urls[$name]}" -o "$stage/$name"
        printf '%s  %s\n' "${sums[$name]}" "$stage/$name" | sha256sum -c --quiet
        chmod 755 "$stage/$name"
    done
    for name in "${updates[@]}"; do
        mv -T "$stage/$name" "$bin/$name"
    done
    echo "Installed $project $tag in ~/bin."
)

setup_github_release spotsh spotsh microvm-ssh-proxy
setup_github_release chesstools ct
setup_github_release bashgpt bashgpt

# Pulumi: https://www.pulumi.com/docs/install/. Install the CLI and its
# language plugins where Pulumi's own installer puts them, but check the
# archive's SHA-256 first, which that installer does not do.
setup_pulumi()
(
    local bin=$HOME/.pulumi/bin latest=https://github.com/pulumi/pulumi/releases/latest
    local pulumi_arch release tag asset url digest answer stage
    case $arch in
        amd64) pulumi_arch=x64 ;;
        arm64) pulumi_arch=arm64 ;;
        *) echo "Skipped Pulumi because $arch is unsupported."; return ;;
    esac
    if [ -n "$dry_run" ]; then
        echo "Would install or update Pulumi in ~/.pulumi/bin from $latest"
        return
    elif ! command -v curl >/dev/null || ! command -v jq >/dev/null; then
        echo "Skipped Pulumi because the installer needs both curl and jq." >&2
        return
    fi

    release=$(curl -fsSL https://api.github.com/repos/pulumi/pulumi/releases/latest)
    tag=$(jq -er '.tag_name' <<<"$release")
    asset=$(jq -r --arg name "pulumi-$tag-linux-$pulumi_arch.tar.gz" '
        .assets[] | select(.name == $name) |
        [.browser_download_url, .digest] | @tsv' <<<"$release")
    read -r url digest <<<"$asset"
    if [[ $url != https://* || ! $digest =~ ^sha256:[0-9a-f]{64}$ ]]; then
        echo "Missing download or SHA-256 for linux/$pulumi_arch in Pulumi $tag." >&2
        return 1
    fi
    if [ -x "$bin/pulumi" ] &&
        [ "$(PULUMI_SKIP_UPDATE_CHECK=true "$bin/pulumi" version 2>/dev/null)" = "$tag" ]; then
        echo "Pulumi $tag is installed."
        return
    fi

    read -r -p "Install Pulumi $tag in ~/.pulumi/bin? [y/N] " answer
    [[ $answer == [Yy]* ]] || return 0
    mkdir -p "$bin"
    stage=$(mktemp -d "$HOME/.pulumi/.install.XXXXXXXX")
    trap 'rm -rf "$stage"' EXIT
    curl -fsSL "$url" -o "$stage/pulumi.tar.gz"
    printf '%s  %s\n' "${digest#sha256:}" "$stage/pulumi.tar.gz" | sha256sum -c --quiet
    tar --no-same-owner -C "$stage" -xzf "$stage/pulumi.tar.gz"
    [ -x "$stage/pulumi/pulumi" ]
    # Drop plugins that the new release no longer ships.
    rm -f "$bin"/pulumi*
    mv "$stage/pulumi"/* "$bin/"
    echo "Installed Pulumi $tag in ~/.pulumi/bin."
)

setup_pulumi
