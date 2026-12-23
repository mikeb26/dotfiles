#!/bin/bash
set -euo pipefail

. ai/install-skills.bash

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME=$tmp/home
repo=$tmp/fixture
root=$HOME/.agents/skills
src=$repo/ai/skills/example
dest=$root/example
backup=$HOME/.dotfiles-backup/initial
dry_run=

run()
{
    [ -n "$dry_run" ] || "$@"
}

say()
{
    printf '%s\n' "$*"
}

backup()
{
    local path=$1 rel=${1#"$HOME"/}
    say "back up $path"
    run mkdir -p "$backup/$(dirname "$rel")"
    run mv "$path" "$backup/$rel"
}

trap 'echo "install-skills test failed at line $LINENO" >&2' ERR
mkdir -p "$src/support/nested" "$repo/ai/skills/incomplete" "$root/unrelated"
printf '%s\n' 'fixture skill' >"$src/SKILL.md"
printf '%s\n' 'support v1' >"$src/support/nested/guide"
printf '%s\n' 'hidden support' >"$src/.support"
printf '%s\n' 'shared support' >"$repo/ai/shared"
ln -s ../../../shared "$src/support/shared"
printf '%s\n' 'user skill' >"$root/unrelated/SKILL.md"
printf '%s\n' 'not a skill' >"$repo/ai/skills/loose-file"

mode=link
install_ai_skills "$root"
[ "$(readlink "$dest")" = "$src" ]
[ "$(cat "$dest/support/nested/guide")" = 'support v1' ]
[ "$(cat "$dest/support/shared")" = 'shared support' ]
[ ! -e "$root/incomplete" ]
[ ! -e "$root/loose-file" ]
output=$(install_ai_skills "$root")
[ -z "$output" ]
[ ! -e "$backup" ]

mode=copy
backup=$HOME/.dotfiles-backup/copy
install_ai_skills "$root"
[ ! -L "$dest" ]
[ "$(readlink "$backup/.agents/skills/example")" = "$src" ]
[ "$(cat "$dest/support/nested/guide")" = 'support v1' ]
[ "$(cat "$dest/.support")" = 'hidden support' ]
[ "$(cat "$dest/support/shared")" = 'shared support' ]
[ ! -L "$dest/support/shared" ]
backup=$HOME/.dotfiles-backup/repeat
output=$(install_ai_skills "$root")
[ -z "$output" ]
[ ! -e "$backup" ]

printf '%s\n' 'support v2' >"$src/support/nested/guide"
[ "$(cat "$dest/support/nested/guide")" = 'support v1' ]
backup=$HOME/.dotfiles-backup/changed
dry_run=1
output=$(install_ai_skills "$root")
[[ "$output" == *"back up $dest"* && "$output" == *"copy ai/skills/example to $dest"* ]]
[ "$(cat "$dest/support/nested/guide")" = 'support v1' ]
[ ! -e "$backup" ]
install_ai_skills "$HOME/.claude/skills"
[ ! -e "$HOME/.claude" ]

dry_run=
install_ai_skills "$root"
[ "$(cat "$dest/support/nested/guide")" = 'support v2' ]
[ "$(cat "$backup/.agents/skills/example/support/nested/guide")" = 'support v1' ]

mode=link
backup=$HOME/.dotfiles-backup/relink
install_ai_skills "$root"
[ "$(readlink "$dest")" = "$src" ]
[ "$(cat "$backup/.agents/skills/example/support/nested/guide")" = 'support v2' ]
[ "$(cat "$root/unrelated/SKILL.md")" = 'user skill' ]

parent=$HOME/.claude/skills
mkdir -p "$HOME/.claude"
ln -s "$repo/ai/skills" "$parent"
install_ai_skills "$parent"
if mode=copy install_ai_skills "$parent" 2>"$tmp/shared-directory"; then
    echo 'copy through a parent link to the source succeeded' >&2
    exit 1
fi
grep -q 'source directory' "$tmp/shared-directory"
[ "$(readlink "$parent")" = "$repo/ai/skills" ]
[ ! -L "$src" ]
[ "$(cat "$src/SKILL.md")" = 'fixture skill' ]
