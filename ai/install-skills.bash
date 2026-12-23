# install_ai_skills DEST_ROOT: install each complete skill under DEST_ROOT.
install_ai_skills()
{
    local root=$1 src dest links

    # A manually linked parent may already expose the source directory.
    # Moving a child to the backup in that case would move the source.
    if [ "$root" -ef "$repo/ai/skills" ]; then
        [ "$mode" = link ] && return 0
        say "cannot copy skills into $root because it points to the source directory" >&2
        return 1
    fi

    for src in "$repo"/ai/skills/*; do
        [ -f "$src/SKILL.md" ] || continue
        dest=$root/${src##*/}

        if [ "$mode" = link ]; then
            if [ -L "$dest" ] && [ "$(readlink -f "$dest")" = "$(readlink -f "$src")" ]; then
                continue
            fi
        elif [ -d "$dest" ] && [ ! -L "$dest" ]; then
            # Copies contain the files themselves, including linked support files.
            links=$(find "$dest" -type l -printf x -quit) || return
            if [ -z "$links" ]; then
                diff -qr "$src" "$dest" >/dev/null && continue
                [ "$?" -eq 1 ] || return 1
            fi
        fi

        if [ -e "$dest" ] || [ -L "$dest" ]; then
            backup "$dest" || return
        fi
        run mkdir -p -- "$root" || return
        if [ "$mode" = link ]; then
            say "link $dest -> $src"
            run ln -sT -- "$src" "$dest" || return
        else
            say "copy ${src#"$repo"/} to $dest"
            run cp -LRpT -- "$src" "$dest" || return
        fi
    done
}
