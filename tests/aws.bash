#!/bin/bash
# Run from the repository root. Stub sudo, dpkg and AWS's installer.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
trap 'echo "AWS test failed at line $LINENO" >&2' ERR
export HOME="$work/home" PATH="$work/bin:/usr/bin:/bin" LC_ALL=C work
mkdir -p "$HOME" "$work/bin"
cat >"$work/bin/dpkg-query" <<'EOF'
#!/bin/bash
[ "${!#}" = awscli ] && [ -n "${test_awscli:-}" ] && echo "$test_awscli"
EOF
cat >"$work/bin/dpkg" <<'EOF'
#!/bin/bash
echo "${test_arch:-amd64}"
EOF
cat >"$work/bin/curl" <<'EOF'
#!/bin/bash
[ "$*" = '-fsSL https://awscli.amazonaws.com/v2/install.sh' ] || exit 1
[ -z "${test_offline:-}" ] || exit 22
echo 'echo "installer $*" >>"$work/calls"'
EOF
cat >"$work/bin/sudo" <<'EOF'
#!/bin/bash
echo "sudo $*" >>"$work/calls"
[ "$1" != bash ] || exec "$@"
EOF
printf '#!/bin/bash\n' | tee "$work/bin/gpg" >"$work/bin/unzip"
chmod +x "$work/bin/"*

# Load the functions in dry-run mode, then exercise one against a scratch
# installation directory.
run()
{
    : >"$work/calls"
    bash -c '
        . ./packages.sh -n >/dev/null
        dry_run=${test_dry_run:-}
        aws_dir=$work/aws-cli
        "$1"
    ' bash "$1" >"$work/log" 2>&1
}

# AWS CLI v2 replaces the Debian package in the list.
./packages.sh -n >"$work/log"
if grep -q '^  awscli ' "$work/log"; then exit 1; fi
grep -q '^  unzip ' "$work/log"

test_dry_run=1 run setup_aws </dev/null
grep -q 'Would install AWS CLI v2' "$work/log"
[ ! -s "$work/calls" ]
test_arch=i386 run setup_aws </dev/null
grep -q 'Skipped AWS CLI v2.*i386' "$work/log"
run setup_aws <<<n
[ ! -s "$work/calls" ]
run setup_aws <<<y
[ "$(cat "$work/calls")" = $'sudo bash -s -- --system\ninstaller --system' ]
if test_offline=1 run setup_aws <<<y; then exit 1; fi

mkdir -p "$work/aws-cli/v2/current/bin"
ln -s /bin/true "$work/aws-cli/v2/current/bin/aws"
run setup_aws </dev/null
grep -q 'AWS CLI v2 is installed' "$work/log"
[ ! -s "$work/calls" ]

# Offer to remove Debian's package only if it is installed.
run remove_old_aws </dev/null
[ ! -s "$work/calls" ]
test_awscli='deinstall ok config-files' run remove_old_aws </dev/null
[ ! -s "$work/calls" ]
export test_awscli='install ok installed'
test_dry_run=1 run remove_old_aws </dev/null
grep -q "Would remove Debian's awscli" "$work/log"
[ ! -s "$work/calls" ]
run remove_old_aws <<<n
[ ! -s "$work/calls" ]
run remove_old_aws <<<y
[ "$(cat "$work/calls")" = 'sudo apt-get remove awscli' ]
