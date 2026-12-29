#!/bin/bash
# install.sh: install the configs in this repository into your home
# directory, replacing what is there.
#
#   ./install.sh [-n] [copy|link] [1x|2x] [fonts] [bash] [claude] [codex] [chatgpt] [emacs] [git] [gdb] [ghostty] [spotsh] [htop] [btop] [gtk] [firefox] [vmware] [kde] [lxqt] [xfwm4] [x11] [xscreensaver]
#
# It asks whether to copy the files or symlink them to this repository,
# this machine's desktop scale (2x for a 4K-class screen), and which
# parts to install, unless given on the command line. -n only shows what
# it would do.
# On root hosts, Claude Code, Codex and ChatGPT are unavailable.
#
# Nothing is deleted: each file it replaces moves to
# ~/.dotfiles-backup/<time>/, keeping its path under your home directory.
# Files it already installed the same way are left alone. Per-machine
# files (bash NN-local*.bash, emacs 90-local-*.el) are never touched.
#
# Nothing here needs root or changes anything outside your home
# directory; packages.sh does the parts that need sudo.

set -euo pipefail

repo=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")
# shellcheck source=bash/bashrc.d/00-hosts.bash
. "$repo/bash/bashrc.d/00-hosts.bash"

galaxy_command='galaxy --root --delay 21311 --count -3 --cycles 318 --no-spin --fps'
backup=$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)
config_home=${XDG_CONFIG_HOME:-$HOME/.config}
data_home=${XDG_DATA_HOME:-$HOME/.local/share}
dry_run=
mode=
scale=
scale_file=$config_home/desktop-scale
parts=()
all_parts=(fonts bash claude codex chatgpt emacs git gdb ghostty spotsh htop btop gtk firefox vmware kde lxqt xfwm4 x11 xscreensaver)
backed_up=0
placed=0

usage()
{
    echo "Usage: $0 [-n] [copy|link] [1x|2x] [fonts] [bash] [claude] [codex] [chatgpt] [emacs] [git] [gdb] [ghostty] [spotsh] [htop] [btop] [gtk] [firefox] [vmware] [kde] [lxqt] [xfwm4] [x11] [xscreensaver]" >&2
    exit 2
}

# run CMD...: run it, unless this is a dry run
run()
{
    [ -n "$dry_run" ] || "$@"
}

# say MESSAGE: report a step, with $HOME shown as ~
say()
{
    echo "  ${*//"$HOME"/\~}"
}

# backup PATH: move PATH out of the way, into the backup directory
backup()
{
    local path=$1 rel=${1#"$HOME"/}
    say "back up $path"
    run mkdir -p "$backup/$(dirname "$rel")"
    # Another install in the same second may have backed up a directory
    # symlink here. Preserve it and never move a file through it.
    run mv -T --backup=numbered -- "$path" "$backup/$rel"
    backed_up=1
}

# place SRC DEST: install the file SRC at DEST by copying or linking,
# backing up whatever DEST was unless it is already the same.
place()
{
    local src=$repo/$1 dest=$2

    if [ "$mode" = link ]; then
        if [ -L "$dest" ] && [ "$(readlink -f "$dest")" = "$src" ]; then
            return
        fi
    elif [ -f "$dest" ] && [ ! -L "$dest" ] && cmp -s "$src" "$dest"; then
        return
    fi

    if [ -e "$dest" ] || [ -L "$dest" ]; then
        backup "$dest"
    fi
    placed=1
    run mkdir -p "$(dirname "$dest")"
    if [ "$mode" = link ]; then
        say "link $dest -> $src"
        run ln -s "$src" "$dest"
    else
        say "copy $1 to $dest"
        run cp -p "$src" "$dest"
    fi
}

# place_dir SRCDIR DESTDIR LOCALGLOB [OMIT]: copy all but OMIT from SRCDIR into
# DESTDIR, and back up files in DESTDIR that are no longer in SRCDIR,
# except per-machine files matching LOCALGLOB and private files that git
# ignores, which a clone doesn't have.
place_dir()
{
    local srcdir=$1 destdir=$2 localglob=$3 omit=${4:-} f name

    for f in "$repo/$srcdir"/*; do
        name=${f##*/}
        [ "$name" = "$omit" ] && continue
        # shellcheck disable=SC2053
        [[ $name == $localglob ]] && continue
        place "$srcdir/$name" "$destdir/$name"
    done
    for f in "$destdir"/*; do
        [ -e "$f" ] || continue
        name=${f##*/}
        # shellcheck disable=SC2053
        [[ $name == $localglob ]] && continue
        [ -e "$repo/$srcdir/$name" ] && continue
        if grep -qsxF "${srcdir##*/}/$name" "$repo/${srcdir%/*}/.gitignore"; then
            continue
        fi
        backup "$f"
    done
}

# uses_scale: whether a part whose settings depend on the scale is being
# installed
uses_scale()
{
    [[ " ${parts[*]} " =~ \ (lxqt|xfwm4|x11)\  ]]
}

# choose_scale: set $scale to this machine's desktop scale, 1 or 2: from
# the command line, or by asking when installing a part that uses it
choose_scale()
{
    local saved= suggest=1 width answer
    [ -n "$scale" ] && return
    [ -f "$scale_file" ] && saved=$(cat "$scale_file")

    if ! uses_scale; then
        scale=${saved:-1}
        return
    fi

    # 3000 pixels or more across is a 4K-class screen
    width=$(xrandr 2>/dev/null | awk '/\*/ { split($1, a, "x"); if (a[1] > w) w = a[1] } END { print w + 0 }') || width=0
    [ "${width:-0}" -ge 3000 ] && suggest=2
    suggest=${saved:-$suggest}
    echo "Desktop scale:"
    echo "  1) 1x, normal"
    echo "  2) 2x, for a 4K-class screen: text, icons, panel and scrollbars doubled"
    read -r -p "Choose 1 or 2 [$suggest]: " answer
    scale=${answer:-$suggest}
    case $scale in
        1|2) ;;
        *) echo "Nothing installed." >&2; exit 1 ;;
    esac
}

# save_scale: keep $scale for ~/.xsessionrc, when a part that uses it is
# being installed
save_scale()
{
    uses_scale || return 0
    [ "$(cat "$scale_file" 2>/dev/null)" = "$scale" ] && return
    say "set the desktop scale to ${scale}x in $scale_file"
    run mkdir -p "$config_home"
    [ -n "$dry_run" ] || echo "$scale" >"$scale_file"
}

install_fonts()
{
    echo "fonts:"
    placed=0
    place_dir fonts/JetBrownsMono "$data_home/fonts/JetBrownsMono" ''
    place fonts/fontconfig.conf "$config_home/fontconfig/conf.d/60-jetbrowns-mono.conf"
    if [ $placed = 1 ] && command -v fc-cache >/dev/null; then
        say "refresh the font cache"
        run fc-cache "$data_home/fonts"
    fi
}

install_bash()
{
    echo "bash:"
    local key omit=
    if is_root_host; then
        omit=23-ai.bash
    else
        for key in OPENAI_API_KEY CODEX_API_KEY; do
            if grep -qsE "^[[:space:]]*(export[[:space:]]+)?$key=" ~/.bashrc; then
                say "note: the old ~/.bashrc sets $key. If needed, set it in ~/.bash_creds (chmod 600)."
            fi
        done
    fi
    place bash/bashrc ~/.bashrc
    place bash/bash_profile ~/.bash_profile
    place bash/bash_logout ~/.bash_logout
    if [ "$mode" = copy ]; then
        place_dir bash/bashrc.d ~/.bashrc.d '[0-9][0-9]-local*' "$omit"
    elif [ -d ~/.bashrc.d ]; then
        say "note: ~/.bashrc.d is not used when linked; per-machine files go in"
        say "      $repo/bash/bashrc.d/NN-local*.bash"
    fi

    local old
    for old in ~/.bash_aliases ~/.bash_alias ~/.bash_funcs; do
        if [ -e "$old" ]; then
            say "note: $old is no longer loaded. Move anything you still need"
            say "      (secrets go in ~/.bash_creds, AWS keys in ~/.aws/credentials)."
        fi
    done

    if [ -f ~/.bash_creds ] && [ -n "$(find ~/.bash_creds -perm /077)" ]; then
        say "make ~/.bash_creds readable only by you"
        run chmod 600 ~/.bash_creds
    fi
}

# Keep settings.json local in both modes. Claude Code also rewrites
# ~/.claude.json as it runs, so set only the keys in claude/claude.json
# there. Run Claude Code once to create that file if it's missing.
install_claude()
{
    echo "claude:"
    if [ ~/.claude -ef "$repo/claude" ]; then
        say "cannot install into ~/.claude because it points to the repository's claude directory" >&2
        return 1
    fi
    merge_ai_hook "$squash_hook" ~/.claude/settings.json "$repo/claude/settings.json"
    place ai/AGENTS.md ~/.claude/CLAUDE.md
    install_ai_skills ~/.claude/skills

    local want=$repo/claude/claude.json dest=~/.claude.json
    local cur='{}' changes line tmp claude
    if ! command -v jq >/dev/null; then
        say "skipped $dest: jq is not installed"
        return
    fi
    [ -L "$dest" ] && dest=$(readlink -f "$dest")
    if [ ! -s "$dest" ]; then
        # just installed, it may not be in PATH yet
        claude=$(command -v claude || echo ~/.local/bin/claude)
        if [ ! -x "$claude" ]; then
            say "skipped $dest: Claude Code is not installed; run"
            say "      ./packages.sh, then install again"
            return
        fi
        # auth status needs no login or terminal; it fails when not
        # logged in, but creates the file all the same
        say "run Claude Code once to create $dest"
        run "$claude" auth status </dev/null >/dev/null 2>&1 || true
        if [ -z "$dry_run" ] && [ ! -s "$dest" ]; then
            say "skipped $dest: Claude Code did not create it"
            return
        fi
    fi
    [ -s "$dest" ] && cur=$(cat "$dest")
    if ! changes=$(jq -r --slurpfile want "$want" '. as $cur | $want[0]
            | to_entries[] | select($cur[.key] != .value)
            | "\(.key) \(.value | tojson) (was \($cur[.key] | tojson))"' \
            <<<"$cur" 2>/dev/null); then
        say "skipped $dest: it is not valid JSON"
        return
    fi
    [ -n "$changes" ] || return 0

    # Copy rather than move it to the backup, and replace it in one step,
    # so a running Claude Code never finds it missing or half written.
    if [ -e "$dest" ]; then
        say "back up $dest"
        run mkdir -p "$backup"
        run cp -p "$dest" "$backup/.claude.json"
        backed_up=1
    fi
    while IFS= read -r line; do
        say "set $line in $dest"
    done <<<"$changes"
    [ -z "$dry_run" ] || return 0

    tmp=$(mktemp "$dest.XXXXXX")    # readable only by you
    jq --slurpfile want "$want" '. + $want[0]' "$dest" >"$tmp"
    mv "$tmp" "$dest"
}

# Codex CLI and ChatGPT Desktop write to the same file. Merge just the
# selected settings, once, so the backup always holds the original file.
install_codex()
{
    local dir=${CODEX_HOME:-$HOME/.codex} dest rel tmp
    # Both clients use the same top-level permissions, before any TOML tables.
    local files=("$repo/codex/permissions.toml")
    if [ "$dir" -ef "$repo/codex" ] || [ "$dir" -ef "$repo/chatgpt" ]; then
        say "cannot install into $dir because it points to a repository settings directory" >&2
        return 1
    fi
    run mkdir -p -m 700 "$dir"
    if [[ " ${parts[*]} " == *" codex "* ]]; then
        echo "codex:"
        merge_ai_hook "$squash_hook" "$dir/hooks.json"
        install_ai_skills ~/.agents/skills
        place ai/AGENTS.md "$dir/AGENTS.md"
        place codex/themes/ghostty-ayu.tmTheme "$dir/themes/ghostty-ayu.tmTheme"
        files+=("$repo/codex/config.toml")
        if [ -n "$dry_run" ]; then
            # The hook's position is known only after merging hooks.json.
            say "apply the saved approval for the standard squash hook in $dir/config.toml"
        else
            files+=("$repo/codex/squash-hook.toml")
        fi
    fi
    if [[ " ${parts[*]} " == *" chatgpt "* ]]; then
        echo "chatgpt:"
        files+=("$repo/chatgpt/config.toml")
    fi

    dest=$dir/config.toml
    if [ -n "$dry_run" ]; then
        tmp=$(mktemp)
    else
        tmp=$(mktemp "$dest.XXXXXX")
    fi
    if ! /usr/bin/python3 "$repo/codex/merge.py" "$dest" "${files[@]}" >"$tmp"; then
        say "skipped $dest"
    elif [ -L "$dest" ] || ! cmp -s "$tmp" "$dest"; then
        if [ -e "$dest" ] || [ -L "$dest" ]; then
            # As for ~/.claude.json, keep the old file in place until
            # its replacement is ready. Never write through a symlink.
            rel=${dest#"$HOME"/}
            say "back up $dest"
            run mkdir -p -m 700 "$backup/$(dirname "$rel")"
            run cp -pP "$dest" "$backup/$rel"
            backed_up=1
        fi
        say "merge ${files[*]#"$repo"/} into $dest"
        run mv "$tmp" "$dest"
    fi
    rm -f "$tmp"
}

install_chatgpt()
{
    [[ " ${parts[*]} " == *" codex "* ]] || install_codex
}

install_emacs()
{
    echo "emacs:"
    # Emacs reads ~/.emacs or ~/.emacs.el before ~/.emacs.d/init.el
    local old
    for old in ~/.emacs ~/.emacs.el; do
        if [ -e "$old" ] || [ -L "$old" ]; then
            backup "$old"
        fi
    done

    place emacs/early-init.el ~/.emacs.d/early-init.el
    placed=0
    place emacs/init.el ~/.emacs.d/init.el
    if [ "$mode" = copy ] && [ $placed = 1 ]; then
        say "note: Customize saves into ~/.emacs.d/init.el; copy changes"
        say "      you want to keep back into $repo/emacs/init.el"
    fi
    place emacs/emacs.bash ~/.emacs.d/emacs.bash
    if [ "$mode" = copy ]; then
        place_dir emacs/init.d ~/.emacs.d/init.d '90-local-*'
    fi
}

install_git()
{
    echo "git:"
    place git/config "$config_home/git/config"
    place git/tkdiffrc ~/.tkdiffrc
    place git/histdiff ~/bin/histdiff

    # ~/.gitconfig is for this machine only and overrides the shared
    # config. Carry over the signing settings and safe directories from
    # an old full config, and back up the rest.
    local gc=~/.gitconfig new key sign dirs dir
    if [ -s "$gc" ] && ! grep -q '^# This machine' "$gc"; then
        key=$(git config -f "$gc" --get user.signingkey || true)
        sign=$(git config -f "$gc" --get commit.gpgsign || true)
        dirs=$(git config -f "$gc" --get-all safe.directory || true)
        backup "$gc"
        new=$(mktemp)
        echo "# This machine's git settings; they override $config_home/git/config." >"$new"
        [ -z "$key" ] || git config -f "$new" user.signingkey "$key"
        [ -z "$sign" ] || git config -f "$new" commit.gpgsign "$sign"
        # leave out directories that are gone, like old /tmp clones
        while IFS= read -r dir; do
            [ -d "$dir" ] && git config -f "$new" --add safe.directory "$dir"
        done <<<"$dirs"
        say "write $gc with this machine's settings:"
        sed 's/^/      /' "$new"
        run cp "$new" "$gc"
        rm -f "$new"
    elif [ ! -e "$gc" ]; then
        # git config --global writes here instead of the shared config
        say "create an empty $gc"
        run touch "$gc"
    fi
}

install_gdb()
{
    echo "gdb:"
    place gdb/gdbinit "$config_home/gdb/gdbinit"
    # gdb reads only the first init file it finds, and this one comes
    # first; move an old one aside so it can't be mistaken for live
    if [ -e ~/.gdbinit ] || [ -L ~/.gdbinit ]; then
        backup ~/.gdbinit
    fi
}

install_ghostty()
{
    echo "ghostty:"
    place ghostty/config.ghostty "$config_home/ghostty/config.ghostty"
    place ghostty/tab-style.css "$config_home/ghostty/tab-style.css"
    place ghostty/ghostty-tab.desktop "$data_home/applications/ghostty-tab.desktop"
}

install_spotsh()
{
    echo "spotsh:"
    place spotsh/config.json "$config_home/spotsh/config.json"
    place spotsh/providers/aws/ec2/spot.json "$config_home/spotsh/providers/aws/ec2/spot.json"
}

# htop rewrites its config file whenever a setting changes in its Setup
# screen, replacing a symlink with a file, so it is always copied.
install_htop()
{
    echo "htop:"
    local mode=copy
    place htop/htoprc "$config_home/htop/htoprc"
}

# btop rewrites its config file when it exits, so it is always copied.
install_btop()
{
    echo "btop:"
    local mode=copy
    place btop/btop.conf "$config_home/btop/btop.conf"
}

# GTK reads its look from settings.ini, gtk.css and ~/.gtkrc-2.0, which
# are installed as files. The settings in gsettings are not files: reset
# the schemas in gtk/gsettings to their defaults and apply the values
# listed there, the same for copy and link. Only keys whose value changes
# are reported.
install_gtk()
{
    echo "gtk:"
    place gtk/gtkrc-2.0 ~/.gtkrc-2.0
    place gtk/gtkrc-2.0-2x ~/.gtkrc-2.0-2x
    place gtk/gtk-3.0/settings.ini "$config_home/gtk-3.0/settings.ini"
    place gtk/gtk-3.0/gtk.css "$config_home/gtk-3.0/gtk.css"
    place gtk/gtk-4.0/settings.ini "$config_home/gtk-4.0/settings.ini"
    place gtk/gtk-4.0/gtk.css "$config_home/gtk-4.0/gtk.css"

    # GTK 2's file dialog keeps its settings in a file
    local gtk2=$config_home/gtk-2.0/gtkfilechooser.ini
    if [ -e "$gtk2" ]; then
        backup "$gtk2"
    fi

    if ! command -v gsettings >/dev/null; then
        say "skipped gsettings: not installed"
        return
    fi

    local -A want=()
    local schemas=() schema key value word rest current default
    while read -r word rest; do
        case $word in
            ''|'#'*) ;;
            reset) schemas+=("$rest") ;;
            *) read -r key value <<<"$rest"; want["$word $key"]=$value ;;
        esac
    done <"$repo/gtk/gsettings"

    for schema in "${schemas[@]}"; do
        if ! gsettings list-schemas | grep -qx "$schema"; then
            say "skipped $schema: not installed"
            continue
        fi
        for key in $(gsettings list-keys "$schema"); do
            current=$(gsettings get "$schema" "$key")
            default=$(GSETTINGS_BACKEND=memory gsettings get "$schema" "$key")
            value=${want["$schema $key"]:-$default}
            [ "$current" = "$value" ] && continue
            if [ "$value" = "$default" ]; then
                say "reset $schema $key (was $current)"
                run gsettings reset "$schema" "$key"
            else
                say "set $schema $key $value (was $current)"
                run gsettings set "$schema" "$key" "$value"
            fi
        done
    done
}

install_firefox()
{
    echo "firefox:"
    local dir path found=0
    for dir in "$config_home/mozilla/firefox" ~/.mozilla/firefox; do
        [ -f "$dir/profiles.ini" ] || continue
        while IFS= read -r path; do
            [[ $path == /* ]] || path=$dir/$path
            [ -d "$path" ] || continue
            place firefox/user.js "$path/user.js"
            found=1
        done < <(sed -n 's/^Path=//p' "$dir/profiles.ini")
    done
    [ $found = 1 ] || say "skipped: no Firefox profile yet; start Firefox once, then install again"
}

# vmware_merge WANTED CURRENT: update the first assignment for each key,
# remove duplicates and append missing keys in repository order.
vmware_merge()
{
    awk -F '[ \t]*=[ \t]*' '
        {
            key = tolower($1)
            sub(/^[ \t]+/, "", key)
        }
        FILENAME == ARGV[1] {
            if (NF < 2 || key ~ /^#/) next
            order[++n] = key
            want[key] = $0
            next
        }
        NF > 1 && key in want {
            if (seen[key]++) next
            # Leave correct entries alone regardless of spacing.
            line = $0
            sub(/^[ \t]+/, "", line)
            sub(/[ \t]*=[ \t]*/, " = ", line)
            match(line, /[ \t]*(#.*)?\r?$/)
            if (substr(line, 1, RSTART - 1) != want[key])
                $0 = want[key] substr(line, RSTART)
        }
        { print }
        END {
            for (i = 1; i <= n; i++)
                if (!seen[order[i]]) print want[order[i]]
        }' "$1" "$2"
}

# vmware_replace FILE OLD NEW: replace the file in one step unless
# Workstation saved another change while we were preparing the update.
vmware_replace()
(
    local tmp
    tmp=$(mktemp "$1.XXXXXX") || return
    trap 'rm -f -- "$tmp"' EXIT
    printf '%s\n' "$3" >"$tmp" || return
    chmod --reference="$1" "$tmp" || return
    if [ "$(<"$1")" != "$2" ]; then
        say "$1 changed during installation. Run the installer again." >&2
        return 1
    fi
    mv -T -- "$tmp" "$1"
)

install_vmware_file()
{
    local mode=copy dest=$HOME/.vmware/$1 current merged
    if [ ! -f "$dest" ]; then
        place "vmware/$1" "$dest"
        return
    fi

    current=$(<"$dest")
    merged=$(vmware_merge "$repo/vmware/$1" "$dest")
    # Replace links from earlier installs even when the contents match.
    if [ ! -L "$dest" ] && [ "$merged" = "$current" ]; then
        return
    fi
    say "back up $dest"
    run mkdir -p -m 700 "$backup/.vmware"
    run cp -pPT --backup=numbered -- "$dest" "$backup/.vmware/$1"
    backed_up=1
    say "update $dest"
    run vmware_replace "$dest" "$current" "$merged"
}

install_vmware()
{
    echo "vmware:"
    if [ ~/.vmware -ef "$repo/vmware" ]; then
        say "cannot install into ~/.vmware because it points to the repository's vmware directory" >&2
        return 1
    fi
    run mkdir -p -m 700 ~/.vmware
    install_vmware_file config
    install_vmware_file preferences
}

install_kde()
{
    echo "kde:"
    place kde/kdeglobals "$config_home/kdeglobals"
    place kde/kdeglobals "$data_home/color-schemes/Ayu.colors"
}

# ini_merge BASE OVERRIDE: print the Qt-style INI file BASE with the
# changes in OVERRIDE: "key=value" sets a key, "-key" removes it, and
# "[-section]" removes a whole section. # lines in OVERRIDE are comments.
ini_merge()
{
    awk '
    FNR == NR {                                  # OVERRIDE
        if ($0 ~ /^[ \t]*(#|$)/) next
        if ($0 ~ /^\[-.*\]$/) { delsec[substr($0, 3, length($0) - 3)] = 1; next }
        if ($0 ~ /^\[.*\]$/) {
            sec = substr($0, 2, length($0) - 2)
            if (!(sec in known)) { known[sec] = 1; order[++nsec] = sec }
            next
        }
        if ($0 ~ /^-/) { del[sec SUBSEP substr($0, 2)] = 1; next }
        i = index($0, "="); k = substr($0, 1, i - 1)
        if (!((sec, k) in set)) keys[sec, ++nkeys[sec]] = k
        set[sec, k] = $0
        next
    }
    function flush(s,    j, k) {              # keys of s not in BASE
        for (j = 1; j <= nkeys[s]; j++) {
            k = keys[s, j]
            if (!((s, k) in done)) print set[s, k]
        }
    }
    function blanks() { for (; pending > 0; pending--) print "" }
    { nbase++ }                                  # BASE
    /^[ \t]*$/ { if (!(cur in delsec)) pending++; next }
    /^\[.*\]$/ {
        if (cur != "" && !(cur in delsec)) flush(cur)
        cur = substr($0, 2, length($0) - 2); seen[cur] = 1
        if (cur in delsec) next
        blanks(); print
        next
    }
    {
        if (cur in delsec) next
        i = index($0, "=")
        if (i > 0) {
            k = substr($0, 1, i - 1)
            if ((cur, k) in del) next
            if ((cur, k) in set) { blanks(); print set[cur, k]; done[cur, k] = 1; next }
        }
        blanks(); print
    }
    END {
        if (cur != "" && !(cur in delsec)) flush(cur)
        for (j = 1; j <= nsec; j++) {
            s = order[j]
            if (s in seen || s in delsec) continue
            if (nbase > 0) print ""
            print "[" s "]"; flush(s); nbase++
        }
    }' "$2" "$1"
}

# LXQt keeps full copies of its settings in ~/.config/lxqt. For each
# file in lxqt/, rebuild it from LXQt's system defaults (/usr/share/lxqt,
# then /etc/xdg/lxqt) with the changes in lxqt/ applied, the same for
# copy and link. Global shortcuts are a complete list, so a new distro
# shortcut can't claim another key. Other files are LXQt's state, moved
# out, so LXQt starts it from its defaults.
install_lxqt()
{
    echo "lxqt:"
    place lxqt/emacs-ghostty ~/.local/bin/emacs-ghostty
    place lxqt/lxqt-qlipper-autostart.desktop "$config_home/autostart/lxqt-qlipper-autostart.desktop"
    local dir=$config_home/lxqt tmp f name sysfile changed=0
    tmp=$(mktemp -d)

    for f in "$repo"/lxqt/*.conf; do
        name=${f##*/}
        : >"$tmp/default"
        if [ "$name" != globalkeyshortcuts.conf ]; then
            for sysfile in "/usr/share/lxqt/$name" "/etc/xdg/lxqt/$name"; do
                if [ -f "$sysfile" ]; then
                    ini_merge "$tmp/default" "$sysfile" >"$tmp/merged"
                    mv "$tmp/merged" "$tmp/default"
                fi
            done
        fi
        sed -e "s|\$DATA_HOME|$data_home|g" -e "s|\$HOME|$HOME|g" \
            -e "s|\$CURSOR_SIZE|$((24 * scale))|g" "$f" >"$tmp/override"
        if [ "$name" = session.conf ] && ! command -v xfwm4 >/dev/null; then
            sed -i '/^window_manager=/d' "$tmp/override"
        fi
        mkdir -p "$tmp/new"
        ini_merge "$tmp/default" "$tmp/override" >"$tmp/new/$name"
    done

    for f in "$tmp"/new/*; do
        name=${f##*/}
        cmp -s "$f" "$dir/$name" && continue
        [ -e "$dir/$name" ] && backup "$dir/$name"
        say "write $dir/$name from lxqt/$name"
        run mkdir -p "$dir"
        run cp "$f" "$dir/$name"
        changed=1
    done
    for f in "$dir"/*; do
        [ -e "$f" ] || continue
        [ -e "$tmp/new/${f##*/}" ] && continue
        backup "$f"
        changed=1
    done
    rm -rf "$tmp"

    if [ $changed = 1 ]; then
        say "note: log out and back in for LXQt to start from these"
    fi
}

# xfconf_system_value CHANNEL PROPERTY: print PROPERTY's value from the
# first system-wide xfconf file for CHANNEL that sets it, if any.
xfconf_system_value()
{
    local dir file
    local IFS=:
    for dir in ${XDG_CONFIG_DIRS:-/etc/xdg}; do
        file=$dir/xfce4/xfconf/xfce-perchannel-xml/$1.xml
        [ -f "$file" ] || continue
        awk -v want="$2" '
            /<property / {
                name = $0; sub(/.*name="/, "", name); sub(/".*/, "", name)
                path[++depth] = name
                p = ""; for (i = 1; i <= depth; i++) p = p "/" path[i]
                if (p == want && match($0, /value="[^"]*"/)) {
                    print substr($0, RSTART + 7, RLENGTH - 8); found = 1; exit
                }
                if ($0 ~ /\/>[[:space:]]*$/) depth--
                next
            }
            /<\/property>/ { depth-- }
            END { exit !found }' "$file" && return
    done
}

# xfwm4_theme DIR BASE: build the Ayu theme in DIR from the xfwm4 theme
# in BASE, with the colors in xfwm4/theme written into its images. The
# images are generated, not stored here, so they follow xfwm4's own.
xfwm4_theme()
{
    local dir=$1 base=$2 f name color value
    local sedargs=()
    while read -r color value; do
        case $color in ''|'#'*) continue ;; esac
        sedargs+=(-e "s/c #[0-9A-Fa-f]* s $color\"/c $value\"/")
    done <"$repo/xfwm4/theme"
    mkdir -p "$dir"
    for f in "$base"/*.xpm; do
        sed "${sedargs[@]}" "$f" >"$dir/${f##*/}"
    done
    for f in "$base"/*.png; do
        cp "$f" "$dir/"
    done
    # the same layout, with fixed title colors
    sed -e 's/^active_text_color=.*/active_text_color=#ffffff/' \
        -e 's/^inactive_text_color=.*/inactive_text_color=#626a73/' \
        -e '/_text_shadow_color=/d' "$base/themerc" >"$dir/themerc"
}

# Replace only xfwm4's shortcuts. Clear the old list before assigning
# keys so a running xfwm4 also releases any old action on a reused key.
xfwm4_shortcuts()
{
    local channel=xfce4-keyboard-shortcuts file=$repo/xfwm4/shortcuts
    local current want prop type value
    # Compare property names and values without xfconf-query's padding.
    current=$(xfconf-query -c "$channel" -p /xfwm4/custom -l -v |
        sed -E 's/[[:blank:]]+/ /' | sort)
    want=$(awk 'NF && $1 !~ /^#/ {print $1, $3}' "$file" | sort)
    [ "$current" = "$want" ] && return

    say "set xfwm4 keyboard shortcuts from xfwm4/shortcuts"
    run xfconf-query -c "$channel" -p /xfwm4/custom -r -R
    while read -r prop type value; do
        case $prop in ''|'#'*) continue ;; esac
        run xfconf-query -c "$channel" -p "$prop" -n -t "$type" -s "$value"
    done <"$file"
}

install_xfwm4()
{
    echo "xfwm4:"
    if ! command -v xfwm4 >/dev/null || ! command -v xfconf-query >/dev/null; then
        say "skipped: xfwm4 is not installed"
        return
    fi

    local base=/usr/share/themes/Default/xfwm4
    [ "$scale" = 2 ] && base=/usr/share/themes/Default-xhdpi/xfwm4
    if [ -d "$base" ]; then
        local themedir=$data_home/themes/Ayu/xfwm4 tmp
        tmp=$(mktemp -d)
        xfwm4_theme "$tmp" "$base"
        if ! diff -rq "$tmp" "$themedir" >/dev/null 2>&1; then
            if [ -e "$themedir" ]; then
                backup "$themedir"
            fi
            say "write the Ayu theme to $themedir"
            run mkdir -p "$themedir"
            run cp -p "$tmp"/* "$themedir/"
        fi
        rm -rf "$tmp"
    else
        say "note: $base is missing; title bars use xfwm4's default theme"
    fi

    local -A want=() type=()
    local props=() prop t value current
    while read -r prop t value; do
        case $prop in ''|'#'*) continue ;; esac
        props+=("$prop"); type[$prop]=$t; want[$prop]=$value
    done <"$repo/xfwm4/settings"

    # Apply the theme before clearing unlisted properties. Reloading it
    # after those resets can crash a running xfwm4 4.20.
    for prop in "${props[@]}"; do
        if current=$(xfconf-query -c xfwm4 -p "$prop" 2>/dev/null); then
            [ "$current" = "${want[$prop]}" ] && continue
            say "set $prop ${want[$prop]} (was $current)"
            run xfconf-query -c xfwm4 -p "$prop" -s "${want[$prop]}"
        else
            say "set $prop ${want[$prop]}"
            run xfconf-query -c xfwm4 -p "$prop" -n -t "${type[$prop]}" -s "${want[$prop]}"
        fi
    done

    for prop in $(xfconf-query -c xfwm4 -l 2>/dev/null); do
        [ -n "${want[$prop]+set}" ] && continue
        # A property from the system channel file can't be removed; it
        # is already the default unless the user changed it.
        [ "$(xfconf-query -c xfwm4 -p "$prop")" = \
          "$(xfconf_system_value xfwm4 "$prop")" ] && continue
        say "reset $prop (was $(xfconf-query -c xfwm4 -p "$prop"))"
        run xfconf-query -c xfwm4 -p "$prop" -r
    done

    xfwm4_shortcuts
}

install_x11()
{
    echo "x11:"
    place x11/xsessionrc ~/.xsessionrc
    # an earlier install used ~/.xprofile, which Debian's SDDM never reads
    if grep -qs '^# ~/.xprofile: sourced by the display manager' ~/.xprofile; then
        backup ~/.xprofile
    fi
    place x11/Xresources ~/.Xresources
}

# xscreensaver_galaxy FILE: print the xscreensaver config FILE changed to
# lock and run only galaxy, as $galaxy_command. "selected" is its position in
# the programs list, counting from 0. Fails if galaxy is not in the list.
xscreensaver_galaxy()
{
    awk -v cmd="$galaxy_command" '
    # an entry ends with \n\ and may be continued over several lines
    function ends() { return $0 ~ /\\n\\$/ }
    FNR == 1 { pass++; inlist = 0 }
    pass == 1 {
        if (inlist && /^[ \t]*$/) inlist = 0
        if (inlist && !cont && /^[- \t]*galaxy[ \t]/ && !line) { line = FNR; sel = n }
        if (inlist) { cont = !ends(); if (!cont) n++ }
        if (/^programs:/) inlist = 1
        next
    }
    FNR == 1 && !line { exit 1 }
    /^lock:/     { print "lock:\t\tTrue"; next }
    /^mode:/     { print "mode:\t\tone"; next }
    /^selected:/ { print "selected:\t" sel; next }
    FNR == line  { print "\t\t\t\t" cmd "\t\\n\\"; skip = !ends(); next }
    skip         { skip = !ends(); next }
    { print }' "$1" "$1"
}

# xscreensaver-settings rewrites ~/.xscreensaver, and the file depends on
# the host, so it is always copied.
install_xscreensaver()
{
    echo "xscreensaver:"
    local mode=copy dest=~/.xscreensaver tmp
    if ! is_root_host; then
        place xscreensaver/xscreensaver "$dest"
        return
    fi

    tmp=$(mktemp)
    if ! xscreensaver_galaxy "$repo/xscreensaver/xscreensaver" >"$tmp"; then
        rm -f "$tmp"
        say "skipped: galaxy is not in xscreensaver/xscreensaver"
        return
    fi
    if [ -L "$dest" ] || ! cmp -s "$tmp" "$dest"; then
        if [ -e "$dest" ] || [ -L "$dest" ]; then
            backup "$dest"
        fi
        say "write $dest: galaxy with password locking for root host $HOST"
        run install -m 0644 "$tmp" "$dest"
    fi
    rm -f "$tmp"
}

# ask PROMPT DEFAULT: read y or n
ask()
{
    local answer
    read -r -p "$1 " answer
    answer=${answer:-$2}
    [[ $answer == [Yy]* ]]
}

part_allowed()
{
    case $1 in
        claude|codex|chatgpt) ! is_root_host ;;
        *) return 0 ;;
    esac
}

while [ $# -gt 0 ]; do
    if ! part_allowed "$1"; then
        echo "Refusing to install $1 on root host $HOST." >&2
        exit 1
    fi
    case $1 in
        -n) dry_run=1 ;;
        copy|link) mode=$1 ;;
        1x|2x) scale=${1%x} ;;
        fonts|bash|claude|codex|chatgpt|emacs|git|gdb|ghostty|spotsh|htop|btop|gtk|firefox|vmware|kde|lxqt|xfwm4|x11|xscreensaver) parts+=("$1") ;;
        *) usage ;;
    esac
    shift
done

if [ -z "$mode" ]; then
    echo "Install by:"
    echo "  1) copying the files (edit them in place; this repository is not needed afterwards)"
    echo "  2) symlinking to this repository ($repo)"
    read -r -p "Choose 1 or 2: " answer
    case $answer in
        1) mode=copy ;;
        2) mode=link ;;
        *) echo "Nothing installed." >&2; exit 1 ;;
    esac
fi

if [ ${#parts[@]} -eq 0 ]; then
    for part in "${all_parts[@]}"; do
        part_allowed "$part" || continue
        ask "Install $part? [Y/n]" y && parts+=("$part")
    done
fi

choose_scale

[ -n "$dry_run" ] && echo "Dry run: nothing will change."
if [[ " ${parts[*]} " =~ \ (claude|codex)\  ]]; then
    # Both clients share the squash hook, even in link mode.
    # shellcheck source=ai/install-hooks.bash
    . "$repo/ai/install-hooks.bash"
    # shellcheck source=ai/install-skills.bash
    . "$repo/ai/install-skills.bash"
    squash_hook=ai-squash-skill-hook
    build_ai_hook "$squash_hook"
fi
save_scale
for part in "${parts[@]}"; do
    "install_$part"
done

if [ $backed_up = 1 ]; then
    if [ -n "$dry_run" ]; then
        echo "Replaced files would go to $backup"
    else
        echo "Replaced files are in $backup"
    fi
fi
