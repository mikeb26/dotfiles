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

The installer applies `settings`, resets unlisted properties in the
`xfwm4` channel to their defaults and resets xfwm4's keyboard shortcuts.
Without xfwm4 installed it does nothing and LXQt keeps its own window
manager.

To see this machine's settings:

```bash
xfconf-query -c xfwm4 -l -v
```

Run `bash tests/xfwm4.bash` from the repository root to test the installer
in a temporary home. It starts its own xfconfd so D-Bus cannot ask systemd
to start one with your real `~/.config`. With `xvfb-run` and `xprop`
installed, it also tests installation with xfwm4 running.
