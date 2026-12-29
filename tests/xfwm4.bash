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
./install.sh copy 1x xfwm4 >/dev/null
[ "$(xfconf-query -c xfwm4 -p /general/cycle_workspaces)" = true ]
[ "$(./install.sh link 1x xfwm4)" = 'xfwm4:' ]
if [ -n "${DISPLAY:-}" ]; then
    kill "$wm"
    wait "$wm" || :
fi
SESSION
