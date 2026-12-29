#!/bin/bash
# Run from the repository root. Always use a private X server and D-Bus.
set -euo pipefail
for cmd in xvfb-run dbus-run-session gdbus lxqt-globalkeysd lxqt-panel lxqt-runner; do
    if ! command -v "$cmd" >/dev/null; then
        echo "Skipping LXQt shortcuts test without $cmd." >&2
        exit 0
    fi
done
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
# Don't activate the desktop portals or mount anything under this home.
sed '/<standard_session_servicedirs/d' /usr/share/dbus-1/session.conf >"$work/bus.conf"
if ! env -i HOME="$work" PATH="$PATH" LANG=C.UTF-8 XDG_RUNTIME_DIR="$work" \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/no-system-bus" \
    XDG_CURRENT_DESKTOP=LXQt XDG_SESSION_TYPE=x11 XDG_MENU_PREFIX=lxqt- \
    XDG_CONFIG_DIRS=/etc:/etc/xdg:/usr/share \
    xvfb-run -a dbus-run-session --config-file="$work/bus.conf" -- \
    bash -euo pipefail 2>"$work/log" <<'SESSION'
./install.sh copy 1x lxqt >/dev/null
trap 'kill $(jobs -pr) 2>/dev/null || :' EXIT
lxqt-globalkeysd &
gdbus wait --session --timeout 5 org.lxqt.global_key_shortcuts
lxqt-panel &
lxqt-runner &

# Query the daemon after the panel has registered its shortcuts. Missing
# disabled entries let the panel silently restore the corresponding keys.
cat >"$HOME/expected" <<'KEYS'
Control+Alt+L xdg-screensaver lock
Control+Alt+T ghostty +new-tab --gtk-single-instance=true
Print screengrab -f
Super_L /panel/mainmenu/show_hide
XF86AudioLowerVolume /panel/volume/down
XF86AudioMute /panel/volume/mute
XF86AudioRaiseVolume /panel/volume/up
XF86Display lxqt-config-monitor
XF86Eject /panel/mount/eject
XF86MonBrightnessDown lxqt-config-brightness -d
XF86MonBrightnessUp lxqt-config-brightness -i
KEYS
for _ in {1..100}; do
    gdbus call --session --dest org.lxqt.global_key_shortcuts --object-path /daemon \
        --method org.lxqt.global_key_shortcuts.daemon.getAllActions |
        sed 's/), /)\n/g' | awk -F"'" '/, true, / { print $2, $8 }' |
        LC_ALL=C sort >"$HOME/actual"
    if cmp -s "$HOME/expected" "$HOME/actual"; then break; fi
    sleep .1
done
diff -u "$HOME/expected" "$HOME/actual"
SESSION
then
    cat "$work/log" >&2
    exit 1
fi
