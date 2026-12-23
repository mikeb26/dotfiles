#!/bin/bash
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
trap 'echo "spotsh test failed at line $LINENO" >&2' ERR
export HOME="$work/home"
unset XDG_CONFIG_HOME

for mode in copy link; do
    if [ "$mode" = link ]; then export XDG_CONFIG_HOME="$HOME/other config"; fi
    dir=${XDG_CONFIG_HOME:-$HOME/.config}/spotsh
    ./install.sh -n "$mode" spotsh >"$work/log"
    [ ! -e "$dir" ]

    mkdir -p "$dir/providers/aws/ec2"
    echo old >"$dir/providers/aws/ec2/spot.json"
    echo local >"$dir/prefs.json"
    ./install.sh "$mode" spotsh >"$work/log"
    grep -qx old "$HOME"/.dotfiles-backup/*/"${dir#"$HOME"/}/providers/aws/ec2/spot.json"
    grep -qx local "$dir/prefs.json"
    for file in config.json providers/aws/ec2/spot.json; do
        cmp "spotsh/$file" "$dir/$file"
        if [ "$mode" = link ]; then
            [ "$(readlink "$dir/$file")" = "$PWD/spotsh/$file" ]
        else
            [ ! -L "$dir/$file" ]
        fi
    done
    [ "$(./install.sh "$mode" spotsh)" = 'spotsh:' ]
done
