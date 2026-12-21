# fonts

JetBrowns Mono, Mike's fork of JetBrains Mono
(<https://github.com/mikeb26/JetBrownsMono>, SIL Open Font License in
`JetBrownsMono/OFL.txt`), used at 12 points (24 at 2x) everywhere: terminal,
editors, and every toolkit's UI font.

`./install.sh fonts` puts the font in `~/.local/share/fonts/JetBrownsMono`
and `fontconfig.conf` in `~/.config/fontconfig/conf.d/`, which makes
JetBrowns Mono the `monospace`, `sans-serif` and `system-ui` font, so
programs that are not configured here, and web pages, use it too. Serif
stays as it was. It then refreshes the font cache.

To check:

```bash
fc-match monospace; fc-match sans-serif
```
