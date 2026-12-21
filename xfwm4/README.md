# xfwm4

`settings` lists the xfwm4 window manager settings that differ from the
defaults, one `PROPERTY TYPE VALUE` per line, as `xfconf-query -c xfwm4`
takes them:

- Focus follows the mouse with no delay; new windows don't take focus.
- Windows move as an outline; dragging past the screen edge does not
  switch workspace.
- Alt+Tab cycles through windows on all workspaces.
- The Ayu theme and JetBrowns Mono Bold 12 titles.

`theme` holds the Ayu theme's colors. `./install.sh xfwm4` builds the
theme in `~/.local/share/themes/Ayu/xfwm4` from xfwm4's Default theme,
or Default-xhdpi at 2x, writing these colors into its images in place of the ones it
would take from GTK. The focused window's title is
bold white and the others are dim grey.

It then removes every other property from the `xfwm4`
xfconf channel, so xfwm4 uses its default, sets the listed ones, and
resets xfwm4's keyboard shortcuts to their defaults. It reports only the
properties it changes. Without xfwm4 installed it does nothing; LXQt
then keeps its own window manager.

To see this machine's settings:

```bash
xfconf-query -c xfwm4 -l -v
```

Testing `install.sh` against a fake home needs its own xfconfd: under
`dbus-run-session`, D-Bus asks systemd to start xfconfd, which then uses
the real `~/.config`. Start
`/usr/lib/x86_64-linux-gnu/xfce4/xfconf/xfconfd` yourself inside the
session first.
