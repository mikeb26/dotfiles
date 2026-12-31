# bash

Mike's bash configuration.

## Layout

```
bashrc             ~/.bashrc: loads bashrc.d/*.bash in name order
bash_profile       ~/.bash_profile: login shells just load ~/.bashrc
bash_logout        ~/.bash_logout: clear the console on logout
bashrc.d/
  00-hosts.bash    short hostname, root and foot pedal hosts (every shell)
  10-env.bash      editor, pager, locale, PATH       (every shell)
  12-dev.bash      Go, Java, .NET, Pulumi             (every shell)
  15-creds.bash    loads ~/.bash_creds                (every shell)
  20-sysinfo.bash  host summary, started in the background
  21-shell.bash    history, shell options, limits
  22-completion.bash  bash-completion, git prompt, aws, BashGPT
  23-ai.bash       Codex command center and completion, Claude Code rm prompts
  25-aws-accounts.bash  names for AWS accounts, not checked in
  30-prompt.bash   [host aws:account]:dir (git)$ prompt
  40-aliases.bash  general aliases, colored man pages
  45-emacs.bash    loads emacs.bash from the Emacs config, vi/vim
  50-functions.bash  rand, loop, tfind
  55-x11.bash      td, xmouse (re-runs ~/.xsessionrc)
  60-aws.bash      AWS inventory shortcuts
  65-bopmatic.bash Bopmatic development, not checked in
  75-games.bash    games
  75-sysctl.bash   kernel settings to have, and sysctlcheck
  80-checks.bash   Dropbox (root hosts only), kernel settings, ~/.bash_creds
  99-sysinfo.bash  prints the host summary
  NN-local*.bash   per-machine settings, not checked in
```

Files numbered 00-19 load in every bash, including non-interactive ones
such as `ssh host command`, so they set environment only and print
nothing. Files numbered 20-99 load only in interactive shells.

Add a file by giving it a number for where it should load; no change to
`bashrc` is needed. Use `$BASHRC_D` to find the directory.

## Install

`./install.sh` at the top of the repository does this, by copying or
linking, and backs up what it replaces. By hand:

Nothing here depends on where the repository lives. Either copy the
files:

```bash
cp bash/bashrc ~/.bashrc
cp bash/bash_profile ~/.bash_profile
cp bash/bash_logout ~/.bash_logout
mkdir -p ~/.bashrc.d && cp -a bash/bashrc.d/. ~/.bashrc.d/
```

or link the three dotfiles to this directory, and `bashrc` finds
`bashrc.d/` beside its real file:

```bash
ln -s "$PWD/bash/bashrc" ~/.bashrc
ln -s "$PWD/bash/bash_profile" ~/.bash_profile
ln -s "$PWD/bash/bash_logout" ~/.bash_logout
```

Bash reads `~/.bash_profile` instead of `~/.profile`, so anything a
distribution put in `~/.profile` no longer runs.

The `emacs` shell function comes from the Emacs config: 45-emacs.bash
loads `~/.emacs.d/emacs.bash`, or else `../emacs/emacs.bash` beside this
directory in the repository.

Bash loads BashGPT completion on every host where
`~/.config/bashgpt/bashgpt_autocomplete.sh` exists.

On [root hosts](../README.md#root-hosts), the installer skips
`23-ai.bash` in copy mode and the file returns immediately in link mode.
Elsewhere, `codex` opens the command center (`codex agents`).
If you supply arguments, `codex` passes them through unchanged. The
first Tab loads `codex completion bash`. The file also turns off
[Claude Code's `rm` prompts](../claude/README.md#settings).

Run `xmouse` (or `xi`) after reconnecting a mouse or trackball. The
[X11 settings](../x11/README.md) define button mappings and pointer speed.

## Foot pedal hosts

`foot_pedal_hosts` in [00-hosts.bash](bashrc.d/00-hosts.bash) lists each
lowercase short hostname and the USB vendor and product IDs of its pedal.
On `hammer`, Bash exports `FOOT_PEDAL_ID=3553:b001` for the PCsensor
FootSwitch. [X11](../x11/) binds the pedal to Ctrl and disables left
Ctrl and Caps Lock on full keyboards. Right Ctrl still works.

## Private files

`25-aws-accounts.bash` and `65-bopmatic.bash` are in `.gitignore`, so a
clone doesn't have them; copy them to each machine by hand. Everything
works without them, but the prompt then shows AWS account numbers
instead of names. `25-aws-accounts.bash` looks like this:

```bash
declare -A awsAcctNames=(
    [123456789012]=work
)
```

`install.sh` installs them when they are in this directory, and leaves
the installed ones alone when they aren't.

## Secrets

Keep passwords, tokens and keys out of this repository. 15-creds.bash
loads `~/.bash_creds`, which lives only in your home directory:

```bash
export MYSQL_PASSWORD=...
export LICHESS_TOKEN=...
```

Make it private with `chmod 600 ~/.bash_creds`; 80-checks.bash warns
if it isn't.

On non-root hosts the installer warns if your old `~/.bashrc` exports
`OPENAI_API_KEY` or `CODEX_API_KEY`. Move any keys you still need to
`~/.bash_creds` before installing.

AWS keys go in `~/.aws/credentials` instead, where the AWS CLI, the
SDKs and spotsh find them without any environment variables.
