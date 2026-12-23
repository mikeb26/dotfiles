# codex

```
config.toml                 settings to merge into ~/.codex/config.toml
permissions.toml            permissions shared with ChatGPT Desktop
squash-hook.toml            approval for the standard squash hook
themes/ghostty-ayu.tmTheme  syntax colors for code blocks and diffs
```

## Install

Both installers skip Codex on [root hosts](../README.md#root-hosts).

`./packages.sh` at the top of the repository offers to install Codex CLI
with [OpenAI's installer](https://learn.chatgpt.com/docs/config-file/environment-variables#installer-variables).
It goes in `~/.local/bin`, which Bash adds to PATH on the next start.

Quit Codex and ChatGPT Desktop before installing settings, since both
write to the same file. Run `./install.sh link bash codex chatgpt` or
use `copy` in place of `link`. Omit `chatgpt` to leave the desktop
preferences alone. If set, `CODEX_HOME` takes the place of `~/.codex`.
Selecting `codex` also installs the [shared squash skill and hook](../ai/).
The installer merges the hook into the local `hooks.json` under
`CODEX_HOME`. The skill stays in `~/.agents/skills/squash/` even with
a custom Codex home.

Codex saves hook approvals by file path and position. The installer
finds **Validate squash requests** in the merged `hooks.json` and writes
its [reviewed hash](squash-hook.toml) to `config.toml`. It only applies
this approval to the standard hook. If you disabled it, it stays disabled.
If you change the hook definition, use `/hooks` to
[review it again](https://learn.chatgpt.com/docs/hooks#review-and-trust-hooks).

In a new Bash shell, `codex` opens the [command center](https://learn.chatgpt.com/docs/cli/reference#codex-agents).
Prompts, options and subcommands work as usual. Tab completes Codex
commands and options.

## Settings

On non-root hosts, installing either client applies
[permissions.toml](permissions.toml). The whole machine is a sandbox,
so both clients get full filesystem and network access and can run
commands without approval prompts.

The terminal supplies the font, background and selection colors.
`ghostty-ayu` uses the [Ghostty](../ghostty/) palette for code blocks
and diffs. Strings are green, keywords blue and types yellow, as in
Emacs. Preview the theme with `/theme`.

The default model is GPT-6.3 Astra with max effort, including in plan
mode. The transcript is full-screen and desktop notifications are off.
Resuming a chat returns to its directory. The status line shows the
model and effort, directory, chat name, branch changes, context left,
and token counts.

`install.sh` copies or links the theme and [`ai/AGENTS.md`](../ai/AGENTS.md),
which says how to split and describe Git commits, under `~/.codex/`.
It merges only the selected keys into `config.toml`, including
[ChatGPT Desktop's](../chatgpt/) if requested.
It backs up the original once. If the file is a symlink, the installer
backs up the link and writes a local file, leaving the target alone.
Merging changes into an existing file uses Debian's `python3-tomlkit`
to keep comments and other settings.

Keep trusted projects, plugins and MCP servers on each machine.
To save a new preference, copy just that key here. The full file may
contain secrets. Sign in locally with `codex login`.
