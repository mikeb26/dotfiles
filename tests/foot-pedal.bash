#!/bin/bash
# Run from the repository root. Never change the running X server.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
trap 'echo "Foot pedal test failed at line $LINENO" >&2' ERR
export HOME="$work/home" PATH="$work/bin:/usr/bin:/bin" DISPLAY=:test work
mkdir -p "$HOME" "$work/bin"
cp x11/xsessionrc "$HOME/.xsessionrc"
cat >"$work/bin/uname" <<'EOF'
#!/bin/sh
echo "$test_host"
EOF
cat >"$work/bin/xinput" <<'EOF'
#!/bin/sh
case $1 in
    list)
        echo 'Virtual core keyboard id=3 [master keyboard (2)]'
        echo 'Virtual core XTEST keyboard id=5 [slave  keyboard (3)]'
        echo "Microsoft Natural Keyboard 4000 id=$keyboard [slave  keyboard (3)]"
        echo 'Microsoft Natural Keyboard 4000 id=9 [slave  keyboard (3)]'
        echo 'PCsensor FootSwitch Keyboard id=10 [slave  keyboard (3)]'
        echo 'Power Button id=11 [slave  keyboard (3)]'
        ;;
    list-props)
        case $2 in
            5) exit 0 ;;
            9|"$keyboard") product='1118, 219' ;; # 045e:00db
            10) product='13651, 45057' ;;        # 3553:b001
            11) product='0, 1' ;;
        esac
        echo "Device Product ID (267): $product"
        echo "Device Node (268): \"/dev/input/event$2\""
        ;;
esac
EOF
cat >"$work/bin/udevadm" <<'EOF'
#!/bin/sh
# Only the main keyboard interface and the pedal report full keyboards.
case $4 in
    /dev/input/event"$keyboard"|/dev/input/event10) echo ID_INPUT_KEYBOARD=1 ;;
    *) echo ID_INPUT_KEY=1 ;;
esac
EOF
cat >"$work/bin/setxkbmap" <<'EOF'
#!/bin/sh
case $* in
    *-print*) cat <<'MAP'
xkb_keymap {
    xkb_keycodes { include "evdev" };
    xkb_types { include "complete" };
    xkb_compat { include "complete" };
    xkb_symbols { include "pc+us+inet(evdev)+ctrl(nocaps)" };
};
MAP
        ;;
    *) echo "setxkbmap $*" >>"$work/log" ;;
esac
EOF
cat >"$work/bin/xkbcomp" <<'EOF'
#!/bin/sh
echo "xkbcomp $*" >>"$work/log"
cat >"$work/map"
EOF
cat >"$work/bin/xkbset" <<'EOF'
#!/bin/sh
echo "xkbset $*" >>"$work/log"
EOF
chmod +x "$work/bin/"*
for cmd in xrdb xset pgrep; do ln -s /bin/true "$work/bin/$cmd"; done

check_keyboard()
{
    diff -u - "$work/log" <<EOF
xkbcomp -w 0 -i $keyboard - :test
xkbset overlay1
EOF
    grep -q 'replace key <LCTL>.*VoidSymbol.*overlay1=<CAPS>' "$work/map"
    grep -q 'replace key <CAPS>.*VoidSymbol' "$work/map"
    [ "$(grep -c 'genKeyEvent=false' "$work/map")" = 2 ]
    if grep -Eq 'ctrl\(nocaps\)|<RCTL>' "$work/map"; then exit 1; fi

    # When XKB is installed, compile offline and check the modifier map.
    if [ -x /usr/bin/xkbcomp ]; then
        /usr/bin/xkbcomp -w 0 -xkb "$work/map" - >"$work/compiled"
        grep -q 'modifier_map Control { <RCTL> }' "$work/compiled"
        if grep -Eq 'modifier_map .*<(LCTL|CAPS)>' "$work/compiled"; then exit 1; fi
    fi
}

# Xsession runs in sh. Reapplying from Bash must find the new device ID.
export test_host=HaMmEr.example.test keyboard=8
. bash/bashrc.d/00-hosts.bash
sh -ec '. "$HOME/.xsessionrc"'
check_keyboard
: >"$work/log"
keyboard=13
SSH_TTY='' bash -c '. bash/bashrc.d/55-x11.bash; xmouse'
check_keyboard

# Ignore an inherited pedal ID on another host, including hammer's VM.
for test_host in hammer-deb13-vm.example.test mouse; do
    : >"$work/log"
    export FOOT_PEDAL_ID=3553:b001
    . bash/bashrc.d/00-hosts.bash
    sh -ec '. "$HOME/.xsessionrc"'
    [ "$(cat "$work/log")" = 'setxkbmap -layout us -option ctrl:nocaps' ]
done
