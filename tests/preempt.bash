#!/bin/bash
# Run from the repository root. Stub sudo, uname and update-grub.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
trap 'echo "Preemption test failed at line $LINENO" >&2' ERR
export HOME="$work/home" PATH="$work/bin:/usr/bin:/bin" LC_ALL=C work
mkdir -p "$HOME" "$work/bin"
cat >"$work/bin/uname" <<'EOS'
#!/bin/bash
[ "$1" = -v ] || exec /usr/bin/uname "$@"
echo "#1 SMP ${test_kernel:-PREEMPT_DYNAMIC} Debian"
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
conf=$work/grub.d/preempt.cfg

# Load the functions in dry-run mode, then run setup_preempt with ANSWER
# on scratch files.
run()
{
    : >"$work/calls"
    bash -c '
        . ./packages.sh -n >/dev/null 2>&1
        dry_run=${test_dry_run:-}
        preempt_conf=$work/grub.d/preempt.cfg
        preempt_debugfs=${test_debugfs:-$work/preempt}
        update_grub=${test_update_grub:-$work/update-grub}
        setup_preempt
    ' bash <<<"$1" >"$work/out" 2>&1
}

# These change nothing
test_dry_run=1 run y
grep -q 'Would make the preemption' "$work/out"
run n
test_kernel=PREEMPT_RT run y
grep -q 'cannot change' "$work/out"
test_update_grub=$work/none run y
grep -q 'no update-grub' "$work/out"
[ ! -s "$work/calls" ] && [ ! -e "$conf" ]

# A failed update-grub leaves nothing behind
if test_grub_fails=1 run y; then false; fi
[ ! -e "$conf" ] && [ ! -e "$work/preempt" ]

# Both the next boot and the running kernel; other options are kept
run y
[ "$(cat "$work/preempt")" = full ]
[ "$(GRUB_CMDLINE_LINUX_DEFAULT=quiet; . "$conf"; echo "$GRUB_CMDLINE_LINUX_DEFAULT")" = 'quiet preempt=full' ]

# Nothing to do the second time
run y
[ ! -s "$work/calls" ]

# A locked-down debugfs is only a warning
rm "$conf"
test_debugfs=$work/none/preempt run y
grep -q 'reboot to use' "$work/out"
[ -e "$conf" ]
echo "Preemption tests passed."
