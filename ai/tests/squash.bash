#!/bin/bash
set -Eeuo pipefail

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
trap 'echo "squash test failed at line $LINENO: $BASH_COMMAND" >&2' ERR
work=$(cd "$work" && pwd -P)

GOCACHE=$(go env GOCACHE)
export GOCACHE GOENV=off GOPROXY=off GOTOOLCHAIN=local
export HOME="$work/home with spaces" CODEX_HOME="$work/codex home"
export XDG_CONFIG_HOME=$work/xdg-config XDG_DATA_HOME=$work/xdg-data
export XDG_CACHE_HOME=$work/xdg-cache XDG_STATE_HOME=$work/xdg-state
export XDG_CONFIG_DIRS=$work/xdg-config XDG_DATA_DIRS=$work/xdg-data
export XDG_RUNTIME_DIR=$work/xdg-runtime TMPDIR="$work/temporary files"
unset BASH_ENV
while IFS= read -r name; do
    unset "$name"
done < <(compgen -e GIT_)

export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_TEMPLATE_DIR=$work/git-template GIT_ALLOW_PROTOCOL=file GIT_TERMINAL_PROMPT=0
export GIT_AUTHOR_NAME='Fixture Author' GIT_AUTHOR_EMAIL=fixture@example.test
export GIT_COMMITTER_NAME='Fixture Author' GIT_COMMITTER_EMAIL=fixture@example.test

mkdir -p "$HOME" "$TMPDIR" "$GIT_TEMPLATE_DIR" "$XDG_RUNTIME_DIR"
cp claude/claude.json "$HOME/.claude.json"
./install.sh copy claude codex

helper=$HOME/.local/bin/ai-squash-skill-hook
[ -x "$helper" ]
[ -f "$HOME/.claude/skills/squash/SKILL.md" ]
[ -f "$HOME/.agents/skills/squash/SKILL.md" ]

configured_hook()
{
    jq -er '
        [.hooks.UserPromptSubmit[].hooks[] | select(.type == "command") | .command]
        | if length == 1 then .[0] else error("expected one hook command") end
    ' "$1"
}

submit()
{
    local checkout=$1 command=$2 prompt=$3
    (
        cd "$checkout"
        jq -nc --arg cwd "$checkout" --arg prompt "$prompt" \
            '{hook_event_name: "UserPromptSubmit", cwd: $cwd, prompt: $prompt}' |
            bash -c "$command"
    )
}

build_history()
(
    local checkout=$1 origin=$2
    git init -q --bare -b main "$origin"
    git init -q -b main "$checkout"
    cd "$checkout"
    git config commit.gpgSign false
    git config tag.gpgSign false
    git config core.fileMode true

    printf '%s\n' 'Initial content' >README
    git add README
    git commit -qm 'Initial commit'
    printf '%s\n' 'Before branching' >conflict.txt
    git add conflict.txt
    git commit -qm 'Published base'
    git -C "$origin" fetch -q "$checkout" refs/heads/main:refs/heads/main
    git remote add origin "$origin"
    git branch backup/keep HEAD

    git switch -qc side
    printf '%s\n' 'Side preference' >conflict.txt
    printf '#!/bin/sh\nexit 0\n' >check.sh
    chmod +x check.sh
    git add conflict.txt check.sh
    git commit -qm 'Add an executable check'
    git switch -q main
    printf '%s\n' 'Main preference' >conflict.txt
    printf '%s\n' 'package abandoned' >foo.go
    git add conflict.txt foo.go
    git commit -qm 'Try an alternative arrangement'

    if git merge -q --no-ff side >"$checkout.merge.log" 2>&1; then
        echo 'expected a merge conflict' >&2
        exit 1
    fi
    [ -n "$(git ls-files --unmerged -- conflict.txt)" ]
    printf '%s\n' 'Resolution recorded in the merge' >conflict.txt
    git add conflict.txt
    git commit -qm 'Resolve conflicting preferences'
    git rm -q foo.go
    git commit -qm 'Abandon the alternative arrangement'
)

rebuild_history()
(
    local candidate=$1 original=$2
    cd "$candidate"
    # Model the agent's commit choices using the surviving changes.
    git restore --source="$original" --staged --worktree -- check.sh
    git commit -qm 'Add an executable check'
    git restore --source="$original" --staged --worktree -- conflict.txt
    git commit -qm 'Reconcile conflicting preferences'
)

exercise()
{
    local name=$1 settings=$2 prefix=$3 outcome=$4
    local checkout="$work/$name checkout" origin="$work/$name origin.git"
    local command original tree base initial origin_refs branches worktrees
    local response id prepared candidate backup record tip finish

    build_history "$checkout" "$origin"
    command=$(configured_hook "$settings")
    original=$(git -C "$checkout" rev-parse HEAD)
    tree=$(git -C "$checkout" rev-parse HEAD^{tree})
    base=$(git -C "$origin" rev-parse refs/heads/main)
    initial=$(git -C "$checkout" rev-parse "$base^")
    origin_refs=$(git -C "$origin" show-ref)
    branches=$(git -C "$checkout" for-each-ref refs/heads)
    worktrees=$(git -C "$checkout" worktree list --porcelain)

    response=$(submit "$checkout" "$command" "$prefix --base $initial")
    jq -e '.decision == "block" and (.reason | contains("published on origin/main"))' \
        <<<"$response" >/dev/null
    [ "$(git -C "$checkout" for-each-ref refs/heads)" = "$branches" ]
    [ "$(git -C "$checkout" worktree list --porcelain)" = "$worktrees" ]
    [ ! -e "$checkout/.git/dotfiles-squash" ]
    [ -z "$(git -C "$checkout" status --porcelain)" ]

    response=$(submit "$checkout" "$command" "$prefix --head $original")
    id=$(jq -er '
        .hookSpecificOutput
        | select(.hookEventName == "UserPromptSubmit")
        | .additionalContext | capture("^squash run (?<id>[0-9a-f]{32})$").id
    ' <<<"$response")
    prepared=$(cd "$checkout" && "$helper" begin "$id")
    jq -e --arg root "$checkout" --arg base "$base" --arg head "$original" \
        '.root == $root and .base == $base and .head == $head' <<<"$prepared" >/dev/null
    candidate=$(jq -er '.worktree' <<<"$prepared")
    backup=$(jq -er '.backup' <<<"$prepared")
    record=$checkout/.git/dotfiles-squash/$id.json

    [[ "$candidate" == "$TMPDIR/"* ]]
    [ -f "$record" ]
    [ -z "$(git -C "$candidate" branch --show-current)" ]
    [ "$(git -C "$candidate" rev-parse HEAD)" = "$base" ]
    [ "$(git -C "$checkout" rev-parse HEAD)" = "$original" ]
    [ "$(git -C "$checkout" rev-parse "refs/heads/$backup")" = "$original" ]

    rebuild_history "$candidate" "$original"
    [ "$(git -C "$candidate" rev-parse HEAD^{tree})" = "$tree" ]
    if [ "$outcome" = reject ]; then
        printf '%s\n' 'Incorrect resolution' >"$candidate/conflict.txt"
        git -C "$candidate" commit -qam 'Change the resolved content'
        tip=$(git -C "$candidate" rev-parse HEAD)
        if finish=$(cd "$checkout" && "$helper" finish "$id" 2>&1); then
            echo 'finish accepted a different candidate tree' >&2
            exit 1
        fi
        [[ "$finish" == *"differs from original tree"* && "$finish" == *"$backup"* ]]
        [ "$(git -C "$checkout" rev-parse HEAD)" = "$original" ]
        [ "$(git -C "$checkout" rev-parse "refs/heads/$backup")" = "$original" ]
        [ "$(git -C "$candidate" rev-parse HEAD)" = "$tip" ]
        [ -f "$record" ]
    else
        tip=$(git -C "$candidate" rev-parse HEAD)
        finish=$(cd "$checkout" && "$helper" finish "$id")
        [ "$finish" = "$tip" ]
        [ "$tip" != "$original" ]
        [ "$(git -C "$checkout" rev-parse HEAD)" = "$tip" ]
        [ "$(git -C "$checkout" rev-parse HEAD^{tree})" = "$tree" ]
        [ "$(git -C "$checkout" show HEAD:conflict.txt)" = 'Resolution recorded in the merge' ]
        git -C "$checkout" merge-base --is-ancestor "$base" "$tip"
        [ "$(git -C "$checkout" rev-list --count --first-parent "$base..$tip")" = 2 ]
        [ -z "$(git -C "$checkout" rev-list --merges "$base..$tip")" ]
        [ -z "$(git -C "$checkout" log --format=%H "$base..$tip" -- foo.go)" ]
        if git -C "$checkout" show-ref --verify --quiet "refs/heads/$backup"; then
            echo "finish left backup $backup" >&2
            exit 1
        fi
        [ ! -e "$candidate" ]
        [ ! -e "$record" ]
    fi

    [ "$(git -C "$checkout" branch --show-current)" = main ]
    [ "$(git -C "$checkout" rev-parse refs/heads/backup/keep)" = "$base" ]
    [ -z "$(git -C "$checkout" status --porcelain)" ]
    [ "$(git -C "$origin" show-ref)" = "$origin_refs" ]
    printf 'Passed %s\n' "$name"
}

exercise claude "$HOME/.claude/settings.json" /squash success
exercise codex "$CODEX_HOME/hooks.json" '$squash' success
exercise wrong-tree "$CODEX_HOME/hooks.json" '$squash' reject
