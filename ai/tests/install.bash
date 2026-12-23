#!/bin/bash
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
trap 'echo "installer test failed at line $LINENO" >&2' ERR

# A previous link-mode install can point settings.json into the repo.
# Use a copy of the sources so a regression cannot damage the checkout.
repo="$work/repo with spaces"
mkdir -p "$repo/bash/bashrc.d" "$work/bin"
cp -a install.sh ai claude codex chatgpt "$repo/"
cp bash/bashrc.d/00-hosts.bash "$repo/bash/bashrc.d/"
GOCACHE=$(go env GOCACHE)
real_go=$(command -v go)
export real_go GOCACHE GOPROXY=off GOTOOLCHAIN=local
export builds=$work/builds
cat >"$work/bin/go" <<'GO'
#!/bin/bash
if [ "$1" = build ]; then echo build >>"$builds"; fi
exec "$real_go" "$@"
GO
chmod +x "$work/bin/go"
export PATH=$work/bin:$PATH

new_home()
{
    export HOME="$work/home $1"
    unset CODEX_HOME
    export XDG_CONFIG_HOME=$HOME/xdg-config XDG_DATA_HOME=$HOME/xdg-data
    export XDG_CACHE_HOME=$HOME/xdg-cache XDG_STATE_HOME=$HOME/xdg-state
    mkdir -p "$HOME"
    cp claude/claude.json "$HOME/.claude.json"
    : >"$builds"
}

check_hook()
{
    [ -f "$1" ]
    [ ! -L "$1" ]
    jq -e --arg command '"$HOME/.local/bin/ai-squash-skill-hook" hook' '
        [.hooks.UserPromptSubmit[].hooks[] |
         select(.type == "command" and .command == $command)] |
        length == 1 and .[0].statusMessage == "Validate squash requests"
    ' "$1" >/dev/null
}

check_skill()
{
    if [ "$mode" = link ]; then
        [ "$(readlink "$1")" = "$repo/ai/skills/squash" ]
    else
        [ ! -L "$1" ]
        diff -r "$repo/ai/skills/squash" "$1"
    fi
}

# Either client installs the shared permissions at the top level.
check_config()
{
    /usr/bin/python3 - "$@" <<'PY'
import sys
import tomllib
from pathlib import Path

dest, *clients = sys.argv[1:]
expected = {"approval_policy": "never", "sandbox_mode": "danger-full-access"}
for client in ("codex", "chatgpt"):
    if client in clients:
        expected.update(tomllib.loads(Path(client, "config.toml").read_text()))
assert tomllib.loads(Path(dest).read_text()) == expected
PY
}

# Check both that only selected clients get hooks and that their other
# settings still install. The second pass should have nothing to replace.
check_clients()
{
    local mode=$1 name=$2
    shift 2
    new_home "$name"
    local dir=$HOME/.codex settings=$HOME/.claude/settings.json
    if [ "$name" = custom ]; then
        export CODEX_HOME="$HOME/custom codex"
        dir=$CODEX_HOME
    fi
    if [[ " $* " == *" claude "* ]]; then
        mkdir -p "$HOME/.claude/skills/unrelated"
        ln -s "$repo/claude/settings.json" "$settings"
    fi
    if [[ " $* " == *" codex "* ]]; then
        mkdir -p "$dir"
        # Upgrade the previous squash command alongside an unrelated hook.
        cat >"$dir/hooks.json" <<'JSON'
{"local":true,"hooks":{"UserPromptSubmit":[{"hooks":[
  {"type":"command","command":"existing"},
  {"type":"command","command":"\"$HOME/.local/bin/dotfiles-ai\" hook","timeout":60}
]}]}}
JSON
    fi
    for pass in 1 2; do
        "$repo/install.sh" "$mode" "$@" >"$work/log"
        [ "$(wc -l <"$builds")" -eq "$pass" ]
        [ -x "$HOME/.local/bin/ai-squash-skill-hook" ]
        if [[ " $* " == *" claude "* ]]; then
            check_hook "$settings"
            jq -e '.attribution.commit == "" and .theme == "auto"' "$settings" >/dev/null
            check_skill "$HOME/.claude/skills/squash"
            [ -d "$HOME/.claude/skills/unrelated" ]
            cmp "$HOME/.claude/CLAUDE.md" ai/AGENTS.md
        else
            [ ! -e "$HOME/.claude" ]
        fi
        if [[ " $* " == *" codex "* ]]; then
            check_hook "$dir/hooks.json"
            jq -e '.local and ([.hooks.UserPromptSubmit[].hooks[]] |
                length == 2 and .[0].command == "existing" and .[1].timeout == 60)' "$dir/hooks.json" >/dev/null
            check_skill "$HOME/.agents/skills/squash"
            [ ! -e "$dir/skills" ]
            cmp "$dir/AGENTS.md" ai/AGENTS.md
            cmp "$dir/themes/ghostty-ayu.tmTheme" codex/themes/ghostty-ayu.tmTheme
            check_config "$dir/config.toml" "$@"
        else
            [ ! -e "$HOME/.agents" ]
            [ ! -e "$dir" ]
        fi
        cmp "$repo/claude/settings.json" claude/settings.json
        cmp "$repo/codex/config.toml" codex/config.toml
        [ ! -e "$repo/codex/hooks.json" ]
    done
    if grep -Eq 'back up |Replaced files' "$work/log"; then
        cat "$work/log" >&2
        exit 1
    fi
    if [ "$name" = custom ]; then
        [ ! -e "$HOME/.codex" ]
    fi
}

check_clients link claude-only claude
check_clients copy codex-only codex
check_clients link both claude codex
check_clients copy reverse codex claude
check_clients link custom chatgpt codex claude

new_home desktop
"$repo/install.sh" link chatgpt >"$work/log"
check_config "$HOME/.codex/config.toml" chatgpt
[ ! -e "$HOME/.codex/hooks.json" ]
[ ! -e "$HOME/.agents" ]
[ ! -e "$HOME/.local/bin/ai-squash-skill-hook" ]
[ ! -s "$builds" ]

new_home dry
"$repo/install.sh" -n link claude codex >"$work/log"
grep -q 'ai-squash-skill-hook' "$work/log"
grep -q 'settings.json' "$work/log"
grep -q 'hooks.json' "$work/log"
[ ! -s "$builds" ]
[ "$(ls -A "$HOME")" = .claude.json ]
cmp "$HOME/.claude.json" claude/claude.json

# A second backup in the same second may encounter a link to a directory.
# Never move the next backup through that link into the source skill.
new_home switches
printf '%s\n' '#!/bin/sh' 'echo 20000101-000000' >"$work/bin/date"
chmod +x "$work/bin/date"
for mode in link copy link; do
    "$repo/install.sh" "$mode" codex >"$work/log"
    check_skill "$HOME/.agents/skills/squash"
    diff -r ai/skills "$repo/ai/skills"
done
saved=$HOME/.dotfiles-backup/20000101-000000/.agents/skills/squash
[ -L "$saved.~1~" ]
[ ! -L "$saved" ]
diff -r ai/skills/squash "$saved"

# Replacing settings inside a manually linked client home could edit
# the repository itself. Leave the user's link and its target alone.
for client in claude codex; do
    new_home "linked-$client"
    ln -s "$repo/$client" "$HOME/.$client"
    if "$repo/install.sh" copy "$client" >"$work/log" 2>&1; then
        echo "installed inside the source $client directory" >&2
        exit 1
    fi
    grep -q 'cannot install into' "$work/log"
    [ "$(readlink "$HOME/.$client")" = "$repo/$client" ]
    diff -r "$client" "$repo/$client"
done
