# xfwm4

`settings` lists the xfwm4 window manager settings that differ from the
defaults, one `PROPERTY TYPE VALUE` per line, as `xfconf-query -c xfwm4`
takes them:

- Focus follows the mouse with no delay; new windows don't take focus.
- Windows move as an outline; dragging past the screen edge does not
  switch workspace.
- The Ayu theme and JetBrowns Mono Bold 12 titles.

`shortcuts` lists every key combination xfwm4 reserves. It uses the same
`PROPERTY TYPE VALUE` format as `settings`. `<Primary>` means Ctrl on X11.

| Shortcut | Action |
| --- | --- |
| Alt+Tab | Cycle through windows on all workspaces |
| Ctrl+Alt+Left | Switch to the workspace on the left |
| Ctrl+Alt+Right | Switch to the workspace on the right |

`theme` holds the Ayu theme's colors. `./install.sh xfwm4` builds the
theme in `~/.local/share/themes/Ayu/xfwm4` from xfwm4's Default theme,
or Default-xhdpi at 2x, writing these colors into its images in place of the ones it
would take from GTK. The focused window's title is
bold white and the others are dim grey.

The installer applies `settings` and resets unlisted properties in the
`xfwm4` channel to their defaults. Without xfwm4 installed it does
nothing and LXQt keeps its own window manager.

In the shared `xfce4-keyboard-shortcuts` channel, the installer replaces
only `/xfwm4/custom`. The `override` flag keeps xfwm4 from copying back
the system defaults at login. This frees Alt+Shift+Tab, Alt+F4,
Ctrl+F1 through Ctrl+F12 and the other default shortcuts. [LXQt](../lxqt/)
manages its shortcuts separately.

To see this machine's settings:

```bash
xfconf-query -c xfwm4 -l -v
xfconf-query -c xfce4-keyboard-shortcuts -p /xfwm4/custom -l -v
```

Run `bash tests/xfwm4.bash` from the repository root to test the installer
in a temporary home. It starts its own xfconfd so D-Bus cannot ask systemd
to start one with your real `~/.config`. With `xvfb-run` and `xprop`
installed, it also checks the shortcuts after restarting xfwm4.
