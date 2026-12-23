# packages.sh can install Go before a new shell picks up the PATH change.
ai_go_fallback=/usr/local/go/bin/go

# build_ai_hook NAME: build cmd/NAME and install it if it changed.
build_ai_hook()
{
    local name=$1 dir=$HOME/.local/bin tmp status=0
    local dest=$dir/$name go_cmd

    if [ -n "$dry_run" ]; then
        say "build $name and install it at $dest if changed"
        return
    fi
    go_cmd=$(command -v go) || go_cmd=$ai_go_fallback
    if [ ! -x "$go_cmd" ]; then
        say "cannot build $dest: Go is not installed"
        return 1
    fi

    run mkdir -p -- "$dir" || return
    tmp=$(mktemp "$dir/.$name.XXXXXX") || return
    (cd -- "$repo/ai/hooks" && GOWORK=off "$go_cmd" build -buildvcs=false -o "$tmp" "./cmd/$name") &&
        chmod 0755 -- "$tmp" &&
        replace_ai_hook_file "$tmp" "$dest" || status=$?
    rm -f -- "$tmp" || return
    return "$status"
}

# merge_ai_hook NAME DEST [PREFERENCES]: merge NAME's registration into DEST.
merge_ai_hook()
{
    local name=$1 dest=$2 dir tmp status=0
    shift 2

    if [ -n "$dry_run" ]; then
        say "merge $name into $dest if changed"
        return
    fi
    if [ -e "$dest" ] && [ ! -f "$dest" ]; then
        say "cannot merge $dest: expected a settings file"
        return 1
    fi

    dir=$(dirname -- "$dest") || return
    run mkdir -p -m 700 -- "$dir" || return
    tmp=$(mktemp "$dir/.$name.XXXXXX") || return
    "$HOME/.local/bin/$name" config "$dest" "$@" >"$tmp" &&
        replace_ai_hook_file "$tmp" "$dest" || status=$?
    rm -f -- "$tmp" || return
    return "$status"
}

# replace_ai_hook_file TMP DEST: back up an existing file without making
# it disappear, then atomically put TMP in its place.
replace_ai_hook_file()
{
    local tmp=$1 dest=$2 rel backup_dir

    if [ -f "$dest" ] && [ ! -L "$dest" ]; then
        if [ ! -x "$tmp" ] || [ -x "$dest" ]; then
            cmp -s -- "$tmp" "$dest" && return 0
            [ "$?" -eq 1 ] || return 1
        fi
    fi

    if [ -e "$dest" ] || [ -L "$dest" ]; then
        rel=$(realpath -ms -- "$dest") || return
        rel=${rel#"$HOME"/}
        backup_dir=$(dirname -- "$backup/$rel") || return
        say "back up $dest"
        run mkdir -p -m 700 -- "$backup_dir" || return
        run cp -pPT --backup=numbered -- "$dest" "$backup/$rel" || return
        backed_up=1
    fi
    say "install $dest"
    run mv -fT -- "$tmp" "$dest"
}
