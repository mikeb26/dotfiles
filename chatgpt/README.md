# chatgpt

Both installers skip ChatGPT Desktop on [root hosts](../README.md#root-hosts).

`./packages.sh` offers to install [ChatGPT Desktop for Linux](https://learn.chatgpt.com/docs/linux/linux-app)
from OpenAI's `.deb` for amd64 or arm64. The package adds a signed APT
repository for updates. Start it from the applications menu or run
`chatgpt` and sign in.

Quit ChatGPT and Codex before running `./install.sh chatgpt`. It merges
the `[desktop]` settings in `config.toml` and the [shared permissions](../codex/permissions.toml)
into `~/.codex/config.toml` in both copy and link mode. Non-root hosts
are sandboxes, so both clients get full filesystem and network access and
can run commands without approval prompts. Include [codex](../codex/)
for the model, effort, terminal settings and Git instructions.

The app uses Ayu dark for code, with the background, text and sky blue
accent from [Ghostty](../ghostty/). The interface, chats and code use
[JetBrowns Mono](../fonts/) at 16 pixels (12 points). The app chooses
the selection colors. Light mode settings stay local.

Ctrl+Enter sends a message. Follow-ups steer the current task. The app
shows steps and opens the terminal at the bottom. Desktop notifications
are off for completed turns, permission requests, questions and dot
messages. The settings also keep the machine awake during work, archive
chats after 14 days, and enable suggestions and external agent import sync.

The desktop profile, sign-in, chat history and project list stay on
the machine.
