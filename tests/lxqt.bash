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
    xvfb-run -a -s '-screen 0 1281x900x24' dbus-run-session --config-file="$work/bus.conf" -- \
    bash -euo pipefail 2>"$work/log" <<'SESSION'
./install.sh copy 1x lxqt >/dev/null
[ -x "$HOME/.local/bin/emacs-ghostty" ]
grep -Fxq 'Hidden=true' "$HOME/.config/autostart/lxqt-qlipper-autostart.desktop"
grep -Fxq 'unattendedMaxNum=0' "$HOME/.config/lxqt/notifications.conf"
panel=$HOME/.config/lxqt/panel.conf
grep -q '^plugins=.*tray, statusnotifier, volume, worldclock$' "$panel"
grep -Fxq 'useAdvancedManualFormat=true' "$panel"
grep -Fxq 'customFormat=ddd MMM d h:mmap' "$panel"
trap 'kill $(jobs -pr) 2>/dev/null || :' EXIT
lxqt-globalkeysd &
gdbus wait --session --timeout 5 org.lxqt.global_key_shortcuts
lxqt-panel &
lxqt-runner &

# Query the daemon after the panel has registered its shortcuts. Missing
# disabled entries let the panel silently restore the corresponding keys.
cat >"$HOME/expected" <<KEYS
Control+Alt+G $HOME/.local/bin/emacs-ghostty split
Control+Alt+L xdg-screensaver lock
Control+Alt+T ghostty +new-tab --gtk-single-instance=true
Print screengrab -f
Shift+Control+Alt+G $HOME/.local/bin/emacs-ghostty restore
Super_L /panel/mainmenu/show_hide
XF86AudioLowerVolume /panel/volume/down
XF86AudioMute /panel/volume/mute
XF86AudioRaiseVolume /panel/volume/up
XF86Display lxqt-config-monitor
XF86Eject eject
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

# Exercise the installed commands with a real window manager and terminal
# when available. Load only Emacs's frame setup, with a private server.
for cmd in xfwm4 ghostty emacs emacsclient xprop wmctrl; do
    if ! command -v "$cmd" >/dev/null; then
        echo "Skipping layout test without $cmd."
        exit 0
    fi
done
/usr/lib/*/xfce4/xfconf/xfconfd &
gdbus wait --session --timeout 5 org.xfce.Xfconf
./install.sh copy 1x xfwm4 emacs ghostty >/dev/null
mkdir -p "$HOME/.local/share/fonts"
ln -s "$PWD/fonts/JetBrownsMono" "$HOME/.local/share/fonts/"
cd "$HOME"
echo '(load (expand-file-name "init.d/40-frames.el" user-emacs-directory))' >.emacs.d/init.el
export EMACS_SOCKET_NAME=$HOME/emacs/server LIBGL_ALWAYS_SOFTWARE=1
# GTK draws its shadows inside the Ghostty window on a composited desktop.
xfwm4 --compositor=on &
for _ in {1..100}; do
    if wmctrl -d | grep -q 'WA:'; then break; fi
    sleep .05
done

layout=$HOME/.local/bin/emacs-ghostty
"$layout" restore
"$layout" split
terminal=$(wmctrl -lx | awk '$3 == "ghostty.com.mitchellh.ghostty" {print $1}')
height=$(wmctrl -d | awk '$2 == "*" {split($9, size, "x"); print size[2]}')
check_layout()
{
    local n=$1 x=$2 width=$3 actual
    for _ in {1..100}; do
        # Wait for GTK to add or remove the shadows, then measure the
        # visible window. The initial X geometry alone can look correct.
        actual=$({
            xprop -id "$terminal" _GTK_FRAME_EXTENTS
            wmctrl -lxG
        } | awk -v id="$terminal" '
            /^_GTK_FRAME_EXTENTS.* = / {
                left=$3+0; right=$4+0; top=$5+0; bottom=$6+0
            }
            $7 == "emacs.Emacs" {n++}
            $7 == "ghostty.com.mitchellh.ghostty" {g++}
            $1 == id {
                x=$3+left; y=$4+top
                w=$5-left-right; h=$6-top-bottom
            }
            END {
                if (n == 1 && !left) exit
                if (n == 2 && left) exit
                print n, g, x, y, w, h
            }')
        if [ "$actual" = "$n 1 $x 0 $width $height" ] &&
            xprop -id "$terminal" _NET_WM_STATE | grep -qw _NET_WM_STATE_FOCUSED; then
            return
        fi
        sleep .05
    done
    wmctrl -lxG >&2
    xprop -id "$terminal" _GTK_FRAME_EXTENTS _NET_WM_STATE >&2
    return 1
}
# With an odd width, the right half gets the extra pixel.
check_layout 1 640 641
"$layout" split
check_layout 1 640 641
"$layout" restore
check_layout 2 0 1281
"$layout" split
check_layout 1 640 641
emacsclient -e '(kill-emacs 0)'
SESSION
then
    cat "$work/log" >&2
    exit 1
fi
