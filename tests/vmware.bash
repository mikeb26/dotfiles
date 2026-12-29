#!/bin/bash
# Run from the repository root. Only touch files in temporary home directories.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
trap 'echo "VMware test failed at line $LINENO" >&2' ERR
unset XDG_CONFIG_HOME

for mode in copy link; do
    export HOME="$work/$mode home"
    mkdir -p "$HOME"
    dir=$HOME/.vmware
    ./install.sh -n "$mode" vmware >"$work/log"
    for file in config preferences; do
        grep -Fq ".vmware/$file" "$work/log"
    done
    [ ! -e "$dir" ]

    # A fresh install always creates both regular files.
    ./install.sh "$mode" vmware >"$work/log"
    for file in config preferences; do
        [ ! -L "$dir/$file" ]
        cmp "vmware/$file" "$dir/$file"
    done
    [ "$(./install.sh "$mode" vmware)" = 'vmware:' ]
    [ ! -e "$HOME/.dotfiles-backup" ]

    # Derive the fixtures from the settings we ship. Give the first key
    # two wrong values, omit the others and keep similarly named keys.
    for file in config preferences; do
        first=$(head -n 1 "vmware/$file")
        key=${first%% *}
        cat >"$work/$file" <<EOF
.encoding = "UTF-8"
# $key = "ignored"
${key}Extra = "keep"
${key//./X} = "keep"
other = "a=b"

EOF
        {
            cat "$work/$file"
            echo "$first  # keep this comment"
            tail -n +2 "vmware/$file"
        } >"$work/$file.expected"
        printf '  %s="wrong"  # keep this comment\n%s = "duplicate"\n' "$key" "$key" >>"$work/$file"
        cp "$work/$file" "$dir/$file"
        chmod 600 "$dir/$file"
    done
    ./install.sh -n "$mode" vmware >"$work/log"
    for file in config preferences; do
        cmp "$work/$file" "$dir/$file"
    done
    [ ! -e "$HOME/.dotfiles-backup" ]
    ./install.sh "$mode" vmware >"$work/log"
    for file in config preferences; do
        cmp "$work/$file" "$HOME"/.dotfiles-backup/*/.vmware/"$file"
        diff -u "$work/$file.expected" "$dir/$file"
        [ ! -L "$dir/$file" ]
        [ "$(stat -c %a "$dir/$file")" = 600 ]
    done

    # Equivalent spacing must not trigger a rewrite or another backup.
    sed -i 's/ = /=/' "$dir/config" "$dir/preferences"
    before=$(stat -c '%i %y' "$dir/config" "$dir/preferences")
    [ "$(./install.sh "$mode" vmware)" = 'vmware:' ]
    [ "$(stat -c '%i %y' "$dir/config" "$dir/preferences")" = "$before" ]
done

# Migrate old links even if the settings already match. Neither target
# should be written through, and each backup should hold the link itself.
export HOME="$work/old links"
dir=$HOME/.vmware
mkdir -p "$dir"
cp vmware/config "$work/old-config"
ln -s "$work/old-config" "$dir/config"
ln -s "$work/preferences" "$dir/preferences"
./install.sh link vmware >"$work/log"
backups=("$HOME"/.dotfiles-backup/*/.vmware)
[ "${#backups[@]}" = 1 ]
for file in config preferences; do
    [ ! -L "$dir/$file" ]
    [ -L "${backups[0]}/$file" ]
done
cmp vmware/config "$dir/config"
cmp vmware/config "$work/old-config"
cmp "$work/preferences.expected" "$dir/preferences"
grep -Fq '"duplicate"' "$work/preferences"

# Workstation saved another setting while the installer prepared its update.
. ./install.sh -n link vmware >"$work/log"
previous=$(<"$dir/preferences")
echo 'other.edit = "keep"' >>"$dir/preferences"
if vmware_replace "$dir/preferences" "$previous" "stale" 2>"$work/log"; then exit 1; fi
grep -Fxq 'other.edit = "keep"' "$dir/preferences"
if compgen -G "$dir/preferences.*" >/dev/null; then exit 1; fi
