# spotsh

Run `./install.sh link spotsh` or `./install.sh copy spotsh` from the
repository root to install two files under `~/.config/spotsh/` (or
`$XDG_CONFIG_HOME/spotsh/`).

- [config.json](config.json) selects AWS EC2 Spot and Debian 13.
- [providers/aws/ec2/spot.json](providers/aws/ec2/spot.json) lists six
  instance types and caps the Spot price at $0.16 per hour.

Other providers and local keys stay in place. Saving changes with
`spotsh config` replaces a symlink with a local file.
