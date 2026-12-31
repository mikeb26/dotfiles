# claude

```
settings.json  preferences to merge into ~/.claude/settings.json
claude.json    keys to set in ~/.claude.json
```

## Install

Both installers skip Claude Code on [root hosts](../README.md#root-hosts).

`./packages.sh` at the top of the repository installs the `claude`
program itself, with Anthropic's installer. It goes in `~/.local/bin`,
which bash's 10-env.bash adds to PATH if it exists when the shell starts.

`./install.sh claude` then installs these settings, and backs up what it
replaces. Quit Claude Code first, since a running one may write
`~/.claude.json` at the same moment. The installer also sets up the
[shared squash skill and hook](../ai/).

## Settings

`settings.json` sets the theme and model effort for every project.
It disables notifications and omits attribution and session links
from commits and pull requests.

The whole machine is a sandbox, so `permissions.defaultMode` starts
every session in bypass mode, which runs tools without approval prompts.
`skipDangerousModePermissionPrompt` accepts that mode's warning in
advance, which background sessions need.

Bypass mode still asks before an `rm` that might remove a critical path,
such as the home directory. Only an environment variable turns that off,
so [`23-ai.bash`](../bash/bashrc.d/23-ai.bash) exports it. Install the
`bash` part too, and start Claude Code from a new shell.

The installer merges these keys and the squash hook into a local
`~/.claude/settings.json` in both modes. It preserves other local
settings and hooks. Keep tokens out of the repository file.

[`ai/AGENTS.md`](../ai/AGENTS.md) says how to split and describe Git
commits. It is copied or linked to `~/.claude/CLAUDE.md`, which Claude
Code reads in every project. [Codex](../codex/) uses the same file.

`claude.json` configures Claude Code to open in the agents view and
group sessions by project directory. The local `~/.claude.json` also
holds Claude Code's own state, so `install.sh` uses `jq` to set only
these keys and keeps the rest, the same way for copy and link. If
the file isn't there yet, it runs `claude auth status` once, which
creates it without needing a login. To keep another preference, add its
key to `claude.json`.
