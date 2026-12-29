# x11

`~/.xsessionrc` sets the desktop scale (see the top README), mouse
speed and keyboard mappings at X11 login. Caps Lock normally acts as Ctrl.

**Ctrl+Alt+Backspace ends the X session immediately.** Unsaved work
can be lost. Ctrl+Alt with keypad plus or minus is available to
applications. Ctrl+Alt+F1 through Ctrl+Alt+F12 still switch virtual
consoles. Linux handles [Magic SysRq](https://docs.kernel.org/admin-guide/sysrq.html)
independently of X11.

On [foot pedal hosts](../bash/README.md#foot-pedal-hosts), left Ctrl and
Caps Lock do nothing on full keyboards. Right Ctrl still works. The pedal
also appears as a keyboard, so `~/.xsessionrc` identifies it by USB ID.

VMware Workstation [changes the host's X11 modifier map][vmware] when
it grabs the keyboard. The pedal sets Ctrl directly with the XKB
`SetMods` action so it still works if left Ctrl drops out of that map.

[vmware]: https://community.broadcom.com/vmware-cloud-foundation/discussion/workstation-1750-enhanced-keyboard-driver-problem

Install both the Bash and X11 configs on these hosts. `./packages.sh`
includes `xkbset` so releasing the keyboard's left Ctrl won't cancel a
held pedal. Run `xmouse` (or `xi`) in a new Bash shell to apply the
settings without logging out. Run it again after reconnecting the pedal
or a keyboard.

On the Kensington Orbit with Scroll Ring (`047d:2048`) and Orbit Optical
(`047d:1022`), press left and right together for a middle click. Both
trackballs can be plugged in at once. After plugging one in, run
`xmouse` (or `xi`) in Bash to reapply the settings to all pointers.

The Orbit Optical uses a custom libinput curve when available. It
approximates adaptive speed 1 for small movements and adds up to 25%
more travel on fast rolls. To tune just the fast rolls, change
`boost=0.25` in `xsession_orbit_optical`. Older drivers keep the usual
speed setting.

On the Holtek mouse (`HID 04d9:a101`), the four buttons from left to
right are left click, middle click, right click and disabled. Rolling
the wheel scrolls as usual. Pressing it does nothing.

Middle-click pastes the current selection (`PRIMARY`) in applications
that support it. At login, `~/.xsessionrc` starts `autocutsel` (from
`packages.sh`) to keep that text in sync with the clipboard (`CLIPBOARD`).
Selecting new text also replaces the clipboard, even when a browser
selects the whole address bar. These settings apply to X11 only.

`Xresources` sets the X pointer (Adwaita), font smoothing, and
Ghostty's font and colors for xterm. The display manager merges it at
login; `xrdb -merge ~/.Xresources` applies it at once.

Install both with `./install.sh x11` at the top of the repository.
