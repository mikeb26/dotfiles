#!/bin/bash
# Run from the repository root. Stub the X commands to leave the desktop alone.
set -euo pipefail
export DISPLAY=:test
unset FOOT_PEDAL_ID
xrdb() { :; }
xset() { :; }
setxkbmap() { :; }
xkbcomp() { cat >/dev/null; }
pgrep() { :; }

xinput()
{
    case $1 in
        list)
            echo "HID 04d9:a101 id=$mouse [slave  pointer  (2)]"
            echo 'PCsensor FootSwitch Mouse id=12 [slave  pointer  (2)]'
            ;;
        list-props)
            case $2 in
                "$mouse") echo 'Device Product ID (267): 1241, 41217' ;;
                12) echo 'Device Product ID (267): 13651, 45057' ;;
            esac
            ;;
        *) echo "xinput $*" ;;
    esac
}

# Only the Holtek gets a new map, even when its X device ID changes.
# Disable the wheel press (2), keep middle click on 3 and scrolling on 4-7.
for mouse in 8 14; do
    . x11/xsessionrc | diff -u <(echo "xinput set-button-map $mouse 1 0 2 4 5 6 7 3 0") -
done
