# Shared AI configuration

[AGENTS.md](AGENTS.md) gives Claude Code and Codex the same Git commit
guidance. The [squash skill](skills/squash/SKILL.md) rebuilds a local
branch's history after a chosen base as a linear series of reviewable
commits. It preserves the base, its ancestors and the exact final
tree. It never pushes.

## Install

The installer refuses to install the clients and their shared tools on
[root hosts](../README.md#root-hosts).

From the repository root, run `./install.sh claude`,
`./install.sh codex` or `./install.sh claude codex`. Installation
requires Go 1.23 or later. The workflow uses Git with
`fetch --porcelain` and `show-ref --exists`. It was tested with Git
2.47.3.

[ai/hooks](hooks/) is one Go module. The [squash command](hooks/cmd/ai-squash-skill-hook/)
uses the [squash package](hooks/squash/) for validation and Git operations.
The installer builds `~/.local/bin/ai-squash-skill-hook` once for both
clients. Run the installer again after editing the Go source, even in
link mode. Link mode symlinks the entire skill directory. Copy mode
installs a self-contained copy.

| Client | Skill directory | Hook settings |
| --- | --- | --- |
| Claude Code | `~/.claude/skills/squash/` | `~/.claude/settings.json` |
| Codex CLI | `~/.agents/skills/squash/` | `$CODEX_HOME/hooks.json` or `~/.codex/hooks.json` by default |

The installer merges the `UserPromptSubmit` hook into the local JSON
file in both modes. It also merges the repository's Claude preferences
if you select `claude`. It preserves unrelated settings, hooks and
skills, and backs up changed files. `./install.sh -n` previews the work.

If you previously installed `dotfiles-ai`, rerun the installer for each
client you use. It updates the registration in place and leaves the old
executable available for clients you haven't upgraded.

In Codex, `/hooks` lists **Validate squash requests** under
`UserPromptSubmit`. The installer applies the [saved approval](../codex/squash-hook.toml)
for the standard hook. If you customize the hook, [review it in Codex](https://learn.chatgpt.com/docs/hooks#review-and-trust-hooks).
Check that the command is `"$HOME/.local/bin/ai-squash-skill-hook" hook`.

## Use

Enter `/squash` in Claude Code or `$squash` in Codex CLI from the
checkout you want to rewrite. Both accept the same arguments in any
order before `--`.

```text
/squash
$squash --base 2b743a1 --head 68d4afa --branch main
/squash --branch feature/foo -- keep the networking changes separate from the UI changes
```

| Argument | Default | Meaning |
| --- | --- | --- |
| `--base <commit>` | `origin/main` | Last commit to preserve. |
| `--head <commit>` | HEAD at submission | Require the current HEAD to match this commit. |
| `--branch <name>` | `main` | Require this branch to be checked out. |
| `--allow-published` | Off | Allow rewriting commits reachable from the freshly fetched `origin/main`. |
| `-- <hint>` | None | Pass the remaining text to the agent as guidance for grouping changes. |

Base and head can be commit IDs, branches, tags or relative revisions
such as `HEAD~3`. Start with a clean index and worktree and no rebase,
merge or cherry-pick in progress.

The hook fetches `main` from `origin` and blocks the run if the fetch
fails or the branch is missing. The base must be a strict ancestor of
HEAD. If upstream advanced beyond your fork point, the default run
stops. You can name an explicit ancestor with `--base`. The hook blocks
the rewrite if any commit in `base..HEAD` is reachable from the refreshed
`origin/main`. Other branches and remotes have no effect.
`--allow-published` waives that check alone.

After validation, the agent builds the series in a temporary detached
worktree. The helper verifies the history and exact tree before moving
the original branch. The process runs through cleanup without an
approval step.

## Recovery

If the skill reports a missing run ID, check the installed hook and
invoke the skill again. Each submission gets its own ID.

The run creates a local `backup/squash-<id>` branch at the original tip
before reconstruction and deletes it after successful verification and
cleanup. If reconstruction or verification fails, keep the reported
backup branch and any remaining candidate worktree while you inspect
them. To give the original tip another name without changing your
checkout, run `git branch recovered-squash backup/squash-ID` with the
reported backup name.

If an error says the branch was updated and final verification or
cleanup failed, Git already moved the branch to the reported new tip.
Run `git status` and `git log -1` in the original checkout to confirm
its current state. Keep the backup and inspect any remaining candidate
before cleaning up. The backup still points to the original tip unless
it was changed separately.
