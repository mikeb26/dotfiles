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
        echo "PCsensor FootSwitch Keyboard id=$pedal [slave  keyboard (3)]"
        echo 'Power Button id=11 [slave  keyboard (3)]'
        ;;
    list-props)
        case $2 in
            5) exit 0 ;;
            9|"$keyboard") product='1118, 219' ;; # 045e:00db
            "$pedal") product='13651, 45057' ;;  # 3553:b001
            11) product='0, 1' ;;
        esac
        echo "Device Product ID (267): $product"
        echo "Device Node (268): \"/dev/input/event$2\""
        ;;
esac
EOF
cat >"$work/bin/udevadm" <<'EOF'
#!/bin/sh
# The pedal may also report itself as a full keyboard.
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
id=all
if [ "$3" = -i ]; then id=$4; fi
cat >"$work/map.$id"
EOF
cat >"$work/bin/xkbset" <<'EOF'
#!/bin/sh
echo "xkbset $*" >>"$work/log"
EOF
chmod +x "$work/bin/"*
for cmd in xrdb xset pgrep; do ln -s /bin/true "$work/bin/$cmd"; done

compile_keymap()
{
    /usr/bin/xkbcomp -w 0 -xkb "$1" - >"$work/compiled"
    # The keypad operators have a single level, even with Ctrl+Alt.
    grep -Eq 'key <KPAD> .*\[ +KP_Add +\]' "$work/compiled"
    grep -Eq 'key <KPSU> .*\[ +KP_Subtract +\]' "$work/compiled"
    [ "$(grep -Ec 'XF86Switch_VT_[0-9]+ \]' "$work/compiled")" = 12 ]

    sed -n '/key <BKSP> {/,/};/p' "$work/compiled" >"$work/backspace"
    grep -q 'type= "CTRL+ALT"' "$work/backspace"
    grep -Eq 'BackSpace, +BackSpace, +NoSymbol, +NoSymbol, +Terminate_Server' "$work/backspace"
}

check_keyboard()
{
    local keys="$work/map.$keyboard" foot="$work/map.$pedal"
    diff -u - "$work/log" <<EOF
xkbcomp -w 0 -i $keyboard - :test
xkbset overlay1
xkbcomp -w 0 -i $pedal - :test
EOF
    grep -q 'replace key <LCTL>.*VoidSymbol.*overlay1=<CAPS>' "$keys"
    grep -q 'replace key <CAPS>.*VoidSymbol' "$keys"
    [ "$(grep -c 'genKeyEvent=false' "$keys")" = 2 ]
    if grep -Eq 'ctrl\(nocaps\)|<RCTL>' "$keys" "$foot"; then exit 1; fi

    # Ctrl must work even if Workstation drops <LCTL> from the modifier map.
    grep -q 'replace key <LCTL>.*Control_L.*repeat=no' "$foot"
    grep -q 'SetMods(modifiers=Control' "$foot"
    if grep -Eq 'overlay1|VoidSymbol|Message\(' "$foot"; then exit 1; fi

    # When XKB is installed, check what each device actually gets.
    if [ -x /usr/bin/xkbcomp ]; then
        compile_keymap "$keys"
        grep -q 'modifier_map Control { <RCTL> }' "$work/compiled"
        if grep -Eq 'modifier_map .*<(LCTL|CAPS)>' "$work/compiled"; then exit 1; fi

        compile_keymap "$foot"
        sed -n '/key <LCTL> {/,/};/p' "$work/compiled" >"$work/left"
        grep -q 'Control_L' "$work/left"
        grep -q 'SetMods(modifiers=Control' "$work/left"
    fi
}

# Xsession runs in sh. Reapplying from Bash must find both new device IDs.
export test_host=HaMmEr.example.test keyboard=8 pedal=10
. bash/bashrc.d/00-hosts.bash
sh -ec '. "$HOME/.xsessionrc"'
check_keyboard
: >"$work/log"
keyboard=13
pedal=14
SSH_TTY='' bash -c '. bash/bashrc.d/55-x11.bash; xmouse'
check_keyboard

# Ignore an inherited pedal ID on another host, including hammer's VM.
for test_host in hammer-deb13-vm.example.test mouse; do
    : >"$work/log"
    export FOOT_PEDAL_ID=3553:b001
    . bash/bashrc.d/00-hosts.bash
    sh -ec '. "$HOME/.xsessionrc"'
    [ "$(cat "$work/log")" = 'xkbcomp -w 0 - :test' ]
    grep -q 'include "ctrl(nocaps)"' "$work/map.all"
    if [ -x /usr/bin/xkbcomp ]; then
        compile_keymap "$work/map.all"
        grep -q 'modifier_map Control { <CAPS> }' "$work/compiled"
    fi
done
