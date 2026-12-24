#!/bin/bash
# Run from the repository root. Stub sudo, uname and update-grub.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
trap 'echo "Clocksource test failed at line $LINENO" >&2' ERR
export HOME="$work/home" PATH="$work/bin:/usr/bin:/bin" LC_ALL=C work
mkdir -p "$HOME" "$work/bin"
cat >"$work/bin/uname" <<'EOS'
#!/bin/bash
[ "$1" = -n ] || exec /usr/bin/uname "$@"
echo "${test_host:-hammer}"
EOS
cat >"$work/bin/sudo" <<'EOS'
#!/bin/bash
echo "sudo $*" >>"$work/calls"
exec "$@"
EOS
cat >"$work/update-grub" <<'EOS'
#!/bin/bash
[ -z "${test_grub_fails:-}" ]
EOS
printf '#!/bin/bash\nexit 22\n' >"$work/bin/curl"
chmod +x "$work/bin/"* "$work/update-grub"
conf=$work/grub.d/tsc.cfg

# Load the functions in dry-run mode, then run setup_tsc with ANSWER
# on scratch files.
run()
{
    : >"$work/calls"
    bash -c '
        . ./packages.sh -n >/dev/null 2>&1
        dry_run=${test_dry_run:-}
        tsc_conf=$work/grub.d/tsc.cfg
        update_grub=${test_update_grub:-$work/update-grub}
        setup_tsc
    ' bash <<<"$1" >"$work/out" 2>&1
}

# Hosts that are not listed get no offer
for host in mouse hammer-deb13-vm.example.test; do
    test_host=$host run y
    [ ! -s "$work/out" ]
    [ ! -s "$work/calls" ] && [ ! -e "$conf" ]
done

# These change nothing
test_dry_run=1 run y
grep -q 'Would make the clocksource' "$work/out"
run n
test_update_grub=$work/none run y
grep -q 'no update-grub' "$work/out"
[ ! -s "$work/calls" ] && [ ! -e "$conf" ]

# A failed update-grub leaves nothing behind
if test_grub_fails=1 run y; then false; fi
[ ! -e "$conf" ]

# The hostname ignores case and the domain; other options are kept
test_host=HaMmEr.example.test run y
grep -q 'Reboot to use' "$work/out"
[ "$(GRUB_CMDLINE_LINUX_DEFAULT=quiet; . "$conf"; echo "$GRUB_CMDLINE_LINUX_DEFAULT")" = 'quiet tsc=reliable clocksource=tsc' ]

# Nothing to do the second time
run y
[ ! -s "$work/calls" ]
echo "Clocksource tests passed."
