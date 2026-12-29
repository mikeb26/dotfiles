#!/bin/bash
# Run from the repository root. Keep xfconfd off the desktop session bus.
set -euo pipefail
for cmd in dbus-run-session gdbus xfconf-query xfwm4; do
    if ! command -v "$cmd" >/dev/null; then
        echo "Skipping xfwm4 test without $cmd." >&2
        exit 0
    fi
done
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
sed '/<standard_session_servicedirs/d' /usr/share/dbus-1/session.conf >"$work/bus.conf"
display=()
if command -v xvfb-run >/dev/null && command -v xprop >/dev/null; then
    display=(xvfb-run -a)
fi
env -i HOME="$work" PATH="$PATH" LANG=C.UTF-8 XDG_RUNTIME_DIR="$work" \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/no-system-bus" \
    "${display[@]}" dbus-run-session --config-file="$work/bus.conf" -- bash -euo pipefail <<'SESSION'
ulimit -c 0
trap 'kill $(jobs -pr) 2>/dev/null || :' EXIT
/usr/lib/*/xfce4/xfconf/xfconfd &
gdbus wait --session --timeout 5 org.xfce.Xfconf
shortcuts() { xfconf-query -c xfce4-keyboard-shortcuts "$@"; }
start_wm()
{
    xfwm4 --sm-client-disable --compositor=off >"$HOME/wm.log" 2>&1 &
    wm=$!
    for _ in {1..100}; do
        if xprop -root _NET_SUPPORTING_WM_CHECK | grep -q 'window id'; then return; fi
        sleep .05
    done
    cat "$HOME/wm.log" >&2
    return 1
}

# When Xvfb is available, start with the live window manager's defaults.
if [ -n "${DISPLAY:-}" ]; then start_wm; fi
shortcuts -p '/commands/custom/<Alt>F2' -n -t string -s keep
shortcuts -p /xfwm4/default -lv >"$HOME/defaults"
shortcuts -p '/xfwm4/custom/<Super>z' -n -t string -s close_window_key
shortcuts -p '/xfwm4/custom/<Alt>Tab' -n -t string -s hide_window_key
shortcuts -lv >"$HOME/before"
./install.sh -n copy 1x xfwm4 >"$HOME/preview"
grep -q 'xfwm4/shortcuts' "$HOME/preview"
shortcuts -lv | diff -u "$HOME/before" -

check_shortcuts()
{
    shortcuts -p /xfwm4/custom -lv | awk '{print $1, $2}' | LC_ALL=C sort >"$HOME/actual"
    diff -u - "$HOME/actual" <<'KEYS'
/xfwm4/custom/<Alt>Tab cycle_windows_key
/xfwm4/custom/<Primary><Alt>Left left_workspace_key
/xfwm4/custom/<Primary><Alt>Right right_workspace_key
/xfwm4/custom/override true
KEYS
    [ "$(shortcuts -p '/commands/custom/<Alt>F2')" = keep ]
    shortcuts -p /xfwm4/default -lv | diff -u "$HOME/defaults" -
    [ "$(xfconf-query -c xfwm4 -p /general/cycle_workspaces)" = true ]
}

./install.sh copy 1x xfwm4 >/dev/null
check_shortcuts
[ "$(./install.sh link 1x xfwm4)" = 'xfwm4:' ]
if [ -n "${DISPLAY:-}" ]; then
    # A missing or mistyped override lets xfwm4 restore the full list.
    kill "$wm"
    wait "$wm" || :
    start_wm
    check_shortcuts
fi
SESSION
