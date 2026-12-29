# VMware Workstation

- [config](config) keeps Workstation from changing the host's X11
  modifier map when it grabs the keyboard. This protects the
  [foot pedal](../bash/README.md#foot-pedal-hosts) on `hammer`. The VM
  can receive the pedal's left Ctrl through its virtual keyboard
  without USB passthrough.
- [preferences](preferences) sets graphics acceleration, renderer and
  auto-fit preferences.

While the VM has the keyboard, [VMware notes][grab] that keyboard LEDs
may be inaccurate and Workstation may miss some shortcuts.

[grab]: https://community.broadcom.com/vmware-cloud-foundation/discussion/workstation-1750-enhanced-keyboard-driver-problem
