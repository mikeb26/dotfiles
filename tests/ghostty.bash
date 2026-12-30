#!/bin/bash
# Run from the repository root. Use Ghostty's own parser in a temporary home.
set -euo pipefail
if ! command -v ghostty >/dev/null; then
    echo "Skipping Ghostty shortcut test without ghostty." >&2
    exit 0
fi
work=$(mktemp -d)
trap 'rm -r -- "$work"' EXIT
export HOME="$work" LC_ALL=C.UTF-8
unset XDG_CONFIG_HOME XDG_DATA_HOME
./install.sh copy ghostty >/dev/null
ghostty +validate-config
ghostty +list-keybinds --plain --default | sort >"$work/defaults"
ghostty +list-keybinds --plain | sort >"$work/active"

# Ghostty 1.4 omits the performable prefix from +list-keybinds.
for key in f1 f2; do
    grep -q "^keybind = performable:$key=" "$HOME/.config/ghostty/config.ghostty"
done

# Compare by action so we catch alternate triggers such as Alt+digit_1.
sed -E '
    /=(open_config|inspector|write_screen_file):/d
    /=(increase|decrease|reset)_font_size(:|$)/d
    /=(new_window|new_tab|close_tab|quit|toggle_fullscreen)(:|$)/d
    /=(move_tab|goto_tab|last_tab)(:|$)/d
    /=(goto_split:next|new_split:down|new_split:right)$/d
    /^keybind = ctrl\+(shift\+)?tab=/b
    /=(previous_tab|next_tab)$/d
' "$work/defaults" >"$work/expected"
cat >>"$work/expected" <<'KEYS'
keybind = f1=goto_split:next
keybind = f2=next_tab
keybind = f3=new_split:down
keybind = f4=new_split:right
KEYS
sort "$work/expected" | diff -u - "$work/active"

# Match exact actions, including arguments such as the export format.
# The last equals sign separates the trigger from the action, even for Ctrl+=.
sed 's/.*=//' "$work/active" >"$work/available"
ghostty +show-config --changes-only=false |
    sed -n 's/^command-palette-entry = .*action:"\([^"]*\)"$/\1/p' >>"$work/available"
while IFS= read -r binding; do
    action=${binding##*=}
    # Use Ctrl+Tab and Ctrl+Shift+Tab instead of direct tab jumps.
    case $action in
        goto_tab:[1-8]|last_tab) continue ;;
    esac
    if ! grep -Fxq "$action" "$work/available"; then
        echo "No shortcut or palette entry left for $binding" >&2
        exit 1
    fi
done <"$work/defaults"
