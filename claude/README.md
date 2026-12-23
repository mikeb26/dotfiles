# claude

```
settings.json  ~/.claude/settings.json: Claude Code settings
claude.json    keys to set in ~/.claude.json
```

## Install

`./packages.sh` at the top of the repository installs the `claude`
program itself, with Anthropic's installer. It goes in `~/.local/bin`,
which bash's 10-env.bash adds to PATH if it exists when the shell starts.

`./install.sh claude` then installs these settings, and backs up what it
replaces. Quit Claude Code first, since a running one may write
`~/.claude.json` at the same moment.

## Settings

`settings.json` holds the settings for every project: no attribution
lines or session links in commits and pull requests, the theme, the
effort level for each model, and no notifications. It is copied or
linked to `~/.claude/settings.json`. Keep tokens out of it.

[`ai/AGENTS.md`](../ai/AGENTS.md) says how to split and describe Git
commits. It is copied or linked to `~/.claude/CLAUDE.md`, which Claude
Code reads in every project. [Codex](../codex/) uses the same file.

The rest of `~/.claude` is left alone.

`claude.json` holds preferences Claude Code keeps in `~/.claude.json`:
open in the agents view, grouped by project directory. That file also
holds Claude Code's own state, so `install.sh` sets only these keys in
it, with `jq`, and keeps the rest, the same way for copy and link. If
the file isn't there yet, it runs `claude auth status` once, which
creates it without needing a login. To keep another preference, add its
key to `claude.json`.
