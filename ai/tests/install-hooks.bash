#!/bin/bash
set -euo pipefail

. ai/install-hooks.bash

real_go=$(command -v go) || real_go=$ai_go_fallback
GOCACHE=$("$real_go" env GOCACHE)
# Keep build settings identical when the restricted PATH also hides the C compiler.
export GOCACHE GOPROXY=off GOTOOLCHAIN=local CGO_ENABLED=0
unset GOWORK
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
trap 'echo "install-hooks test failed at line $LINENO" >&2' ERR
export HOME=$work/home
export XDG_CONFIG_HOME=$HOME/.config
repo=$work/fixture
backup=$HOME/.dotfiles-backup/initial
backed_up=0
dry_run=
mode=link
hook=ai-squash-skill-hook
binary=$HOME/.local/bin/$hook
settings=$HOME/.claude/settings.json
prefs=$repo/preferences.json
mkdir -p "$repo/ai" "$work/no-toolchain"
cp -a ai/hooks "$repo/ai/hooks"
# An unrelated parent workspace excludes the hook module.
printf 'module example.test/other\n\ngo 1.23\n' >"$repo/go.mod"
printf 'go 1.23\n\nuse .\n' >"$repo/go.work"
printf '%s\n' '{"managed": true}' >"$prefs"

run()
{
    if [ "${fail_rename:-}" = 1 ] && [ "$1" = mv ]; then
        # The original symlink must stay in place until the final rename.
        [ -L "$settings" ] || return 99
        return 23
    fi
    [ -n "$dry_run" ] || "$@"
}

say()
{
    printf '%s\n' "$*"
}

# A dry run works even before installation and without Go in PATH.
[ "$ai_go_fallback" = /usr/local/go/bin/go ]
dry_run=1
output=$(PATH=$work/no-toolchain ai_go_fallback=$work/missing/bin/go build_ai_hook "$hook")
[[ $output == *"build $hook"* ]]
output=$(PATH=$work/no-toolchain merge_ai_hook "$hook" "$settings" "$prefs")
[[ $output == *"merge $hook"* ]]
[ ! -e "$HOME" ]
dry_run=
if PATH=$work/no-toolchain ai_go_fallback=$work/missing/bin/go build_ai_hook "$hook" >"$work/missing-go"; then
    echo 'build succeeded without Go' >&2
    exit 1
fi
grep -q 'Go is not installed' "$work/missing-go"
[ ! -e "$HOME" ]

# Simulate a newly installed toolchain outside PATH without changing /usr/local.
for tool in mkdir mktemp chmod mv rm; do
    ln -s "$(command -v "$tool")" "$work/no-toolchain/$tool"
done
PATH=$work/no-toolchain ai_go_fallback=$real_go build_ai_hook "$hook"
[ -f "$binary" ]
[ -x "$binary" ]
[ ! -L "$binary" ]
[ ! -e "$backup" ]
cp "$binary" "$work/initial-binary"
output=$(build_ai_hook "$hook")
[ -z "$output" ]
[ ! -e "$backup" ]

# Modify source without touching the real checkout, then rebuild in link mode.
main=$repo/ai/hooks/cmd/$hook/main.go
printf '\nfunc init() { if os.Getenv("DOTFILES_FIXTURE_PROBE") == "1" { fmt.Fprintln(os.Stderr, "fixture rebuild") } }\n' >>"$main"
backup=$HOME/.dotfiles-backup/rebuild
build_ai_hook "$hook"
if cmp -s "$binary" "$work/initial-binary"; then
    echo 'binary was not rebuilt after the source changed' >&2
    exit 1
fi
cmp "$backup/.local/bin/$hook" "$work/initial-binary"
[ "$backed_up" = 1 ]
cp "$binary" "$work/rebuilt-binary"

cp "$main" "$work/good-main"
printf '\ninvalid Go source\n' >>"$main"
backup=$HOME/.dotfiles-backup/build-failed
if build_ai_hook "$hook" 2>"$work/build-error"; then
    echo 'invalid Go source compiled' >&2
    exit 1
fi
[ -s "$work/build-error" ]
cmp "$binary" "$work/rebuilt-binary"
[ ! -e "$backup" ]
cp "$work/good-main" "$main"

mkdir -p "$(dirname "$settings")"
printf '%s\n' '{"keep": "local"}' >"$settings"
cp "$settings" "$work/initial-settings"
backup=$HOME/.dotfiles-backup/merge
merge_ai_hook "$hook" "$settings" "$prefs"
grep -q '"keep": "local"' "$settings"
grep -q '"managed": true' "$settings"
[ "$(grep -c "$hook" "$settings")" -eq 1 ]
cmp "$backup/.claude/settings.json" "$work/initial-settings"
backup=$HOME/.dotfiles-backup/noop
output=$(merge_ai_hook "$hook" "$settings" "$prefs")
[ -z "$output" ]
[ ! -e "$backup" ]

printf '%s\n' '{ invalid' >"$settings"
cp "$settings" "$work/invalid-settings"
if merge_ai_hook "$hook" "$settings" "$prefs" 2>"$work/invalid-json"; then
    echo 'malformed settings were accepted' >&2
    exit 1
fi
grep -q 'local settings' "$work/invalid-json"
cmp "$settings" "$work/invalid-settings"
[ ! -e "$backup" ]

linked=$work/linked-settings
printf '%s\n' '{"keep": "symlink target"}' >"$linked"
cp "$linked" "$work/initial-linked"
ln -sf "$linked" "$settings"
backup=$HOME/.dotfiles-backup/failed-replace
if fail_rename=1 merge_ai_hook "$hook" "$settings" "$prefs"; then
    echo 'failed rename was reported as success' >&2
    exit 1
else
    [ "$?" -eq 23 ]
fi
[ "$(readlink "$settings")" = "$linked" ]
cmp "$linked" "$work/initial-linked"
merge_ai_hook "$hook" "$settings" "$prefs"
[ ! -L "$settings" ]
[ "$(readlink "$backup/.claude/settings.json")" = "$linked" ]
[ "$(readlink "$backup/.claude/settings.json.~1~")" = "$linked" ]
grep -q '"keep": "symlink target"' "$settings"
grep -q '"managed": true' "$settings"
cmp "$linked" "$work/initial-linked"
[ -z "$(find "$HOME" -name ".$hook.*" -print)" ]
