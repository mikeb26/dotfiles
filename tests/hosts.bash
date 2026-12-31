#!/bin/bash
# Run from the repository root. Only packages.sh's dry run is used.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
trap 'echo "host test failed at line $LINENO" >&2' ERR
export HOME="$work/home" PATH="$work/bin:/usr/bin:/bin"
export XDG_CONFIG_HOME=$HOME/.config CODEX_HOME=$HOME/.codex
unset CODEX_INSTALL_DIR
mkdir -p "$HOME" "$work/bin"

cat >"$work/bin/uname" <<'EOF'
#!/bin/bash
if [ "$1" = -n ]; then echo "$test_host"; else exec /usr/bin/uname "$@"; fi
EOF
# Show all missing dependencies regardless of the machine running the test.
printf '%s\n' '#!/bin/bash' 'exit 1' >"$work/bin/dpkg-query"
printf '%s\n' '#!/bin/bash' 'echo amd64' >"$work/bin/dpkg"
chmod +x "$work/bin/"*

# A missing hostname must not enable the AI installers.
export test_host=
if ./install.sh copy codex >"$work/log" 2>&1; then exit 1; fi
grep -q 'Cannot determine' "$work/log"
if ./packages.sh -n >"$work/log" 2>&1; then exit 1; fi
grep -q 'Cannot determine' "$work/log"

for test_host in hAmMeR.example.test mouse sati VISHNU; do
    ./install.sh link xscreensaver >"$work/log"
    [ ! -L "$HOME/.xscreensaver" ]
    grep -Eq '^lock:[[:space:]]+True$' "$HOME/.xscreensaver"
    grep -Eq '^lockTimeout:[[:space:]]+0:00:00$' "$HOME/.xscreensaver"
    grep -Eq '^mode:[[:space:]]+one$' "$HOME/.xscreensaver"
    awk '
        /^selected:/ { selected = $2 }
        /^programs:/ { programs = 1 }
        programs && $1 == "galaxy" && $2 == "--root" { found = (n == selected) }
        programs && /\\n\\$/ { n++ }
        END { exit !found }
    ' "$HOME/.xscreensaver"
done
[ ! -e "$HOME/.dotfiles-backup" ]

# Only foot-pedal hosts need the keyboard overlay.
test_host=hAmMeR.example.test ./packages.sh -n >"$work/log"
grep -q '^  xkbset ' "$work/log"

# Reject even mixed requests before writing files or building a hook.
for client in claude codex chatgpt; do
    if ./install.sh copy bash "$client" >"$work/log" 2>&1; then exit 1; fi
    grep -q "Refusing to install $client on root host" "$work/log"
done
[ "$(ls -A "$HOME")" = .xscreensaver ]
if ./install.sh -n link codex >"$work/log" 2>&1; then exit 1; fi
grep -q 'Refusing to install codex' "$work/log"

# A terminal makes read -p display its prompts. Decline every part.
printf 'n\n%.0s' {1..30} | script -qec './install.sh -n copy 1x' /dev/null >"$work/log"
grep -q 'Install emacs?' "$work/log"
if grep -Eq 'Install (claude|codex|chatgpt)\?' "$work/log"; then exit 1; fi

./packages.sh -n >"$work/log"
if grep -q '^  xkbset ' "$work/log"; then exit 1; fi
grep -q '^  xscreensaver-data ' "$work/log"
grep -q '^  jq ' "$work/log"
if grep -Eiq 'tomlkit|claude|codex|chatgpt' "$work/log"; then exit 1; fi

./install.sh copy bash emacs >"$work/log"
[ ! -e "$HOME/.bashrc.d/23-ai.bash" ]
cmp emacs/init.d/70-ai.el "$HOME/.emacs.d/init.d/70-ai.el"

# Check copied and linked settings with both tools already present.
mkdir -p "$HOME/.config/bashgpt"
echo 'bashgpt_loaded=yes' >"$HOME/.config/bashgpt/bashgpt_autocomplete.sh"
ln -s /bin/true "$work/bin/codex"
check_bash()
(
    local dir=$2
    unset CLAUDE_CODE_EVEN_MORE_DANGEROUSLY_SKIP_PERMISSIONS
    . "$dir/00-hosts.bash"
    . "$dir/22-completion.bash"
    if [ -f "$dir/23-ai.bash" ]; then
        . "$dir/23-ai.bash"
    fi
    [ "${bashgpt_loaded:-}" = yes ]
    if [ "$1" = root ]; then
        if declare -F codex >/dev/null || complete -p codex 2>/dev/null; then exit 1; fi
        [ -z "${CLAUDE_CODE_EVEN_MORE_DANGEROUSLY_SKIP_PERMISSIONS:-}" ]
    else
        declare -F codex >/dev/null
        complete -p codex >/dev/null
        [ "$CLAUDE_CODE_EVEN_MORE_DANGEROUSLY_SKIP_PERMISSIONS" = 1 ]
    fi
)
check_bash root "$HOME/.bashrc.d"
check_bash root bash/bashrc.d

# A VM whose name starts with a root hostname is a separate host.
test_host=hammer-deb13-vm.example.test
check_bash vm bash/bashrc.d
./install.sh copy bash xscreensaver >"$work/log"
cmp bash/bashrc.d/23-ai.bash "$HOME/.bashrc.d/23-ai.bash"
check_bash vm "$HOME/.bashrc.d"
cmp xscreensaver/xscreensaver "$HOME/.xscreensaver"
grep -Eq '^mode:[[:space:]]+blank$' "$HOME/.xscreensaver"
grep -Eq '^lock:[[:space:]]+False$' "$HOME/.xscreensaver"
./packages.sh -n >"$work/log"
for item in python3-tomlkit 'Claude Code' 'Codex CLI' 'ChatGPT Desktop'; do
    grep -q "$item" "$work/log"
done
