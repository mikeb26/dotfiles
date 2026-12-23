#!/bin/bash
# Run from the repository root. Use local files for GitHub downloads.
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
trap 'echo "release test failed at line $LINENO" >&2' ERR
export HOME="$work/home with spaces" PATH="$work/bin:/usr/bin:/bin" LC_ALL=C
export fixtures=$work/fixtures
mkdir -p "$HOME" "$work/bin" "$fixtures"
ln -s /bin/false "$work/bin/dpkg-query"
cat >"$work/bin/dpkg" <<'EOF'
#!/bin/bash
echo "${test_arch:-amd64}"
EOF
cat >"$work/bin/curl" <<'EOF'
#!/bin/bash
set -eu
echo "$2" >>"$fixtures/requests"
case $2 in
    https://api.github.com/repos/mikeb26/*/releases/latest)
        project=${2%/releases/latest}
        cat "$fixtures/${project##*/}.json" ;;
    https://example.test/*) cp "$fixtures/${2##*/}" "$4" ;;
    *) exit 1 ;;
esac
EOF
chmod +x "$work/bin/"{curl,dpkg}

./packages.sh -n >"$work/log"
grep -q 'spotsh microvm-ssh-proxy' "$work/log"
grep -q ' ct .*chesstools/releases/latest' "$work/log"
grep -q 'bashgpt' "$work/log"
test_arch=arm64 ./packages.sh -n >"$work/log"
for project in spotsh chesstools bashgpt; do
    grep -q "Skipped $project .*arm64" "$work/log"
done
[ ! -e "$fixtures/requests" ]

# Load the functions in dry-run mode, then exercise just the release installer.
install_release()
{
    bash -c '
        . ./packages.sh -n >/dev/null
        dry_run=
        setup_github_release "$@"
    ' bash "$@"
}

release()
{
    local project=$1 name sum
    shift
    for name; do
        echo "new $name" >"$fixtures/$name"
        sum=$(sha256sum <"$fixtures/$name")
        printf '{"name":"%s","browser_download_url":"https://example.test/%s","digest":"sha256:%s"}\n' \
            "$name" "$name" "${sum%% *}"
    done | jq -s '{tag_name:"v1", assets:.}' >"$fixtures/$project.json"
}

release chesstools ct
release bashgpt bashgpt
release spotsh microvm-ssh-proxy spotsh
install_release chesstools ct <<<n
[ ! -e "$HOME/bin" ]
install_release chesstools ct <<<y
install_release bashgpt bashgpt <<<y

# A corrupt helper must leave both previously installed binaries intact.
echo old >"$HOME/bin/spotsh"
echo old >"$HOME/bin/microvm-ssh-proxy"
chmod +x "$HOME/bin/spotsh" "$HOME/bin/microvm-ssh-proxy"
echo corrupt >"$fixtures/microvm-ssh-proxy"
if install_release spotsh spotsh microvm-ssh-proxy <<<y >"$work/log" 2>&1; then exit 1; fi
grep -q 'microvm-ssh-proxy: FAILED' "$work/log"
[ "$(cat "$HOME/bin/spotsh")" = old ]
[ "$(cat "$HOME/bin/microvm-ssh-proxy")" = old ]
[ -z "$(find "$HOME/bin" -name '.spotsh.*')" ]

release spotsh microvm-ssh-proxy spotsh
install_release spotsh spotsh microvm-ssh-proxy <<<y
for name in spotsh microvm-ssh-proxy ct bashgpt; do
    cmp "$fixtures/$name" "$HOME/bin/$name"
    [ -x "$HOME/bin/$name" ]
done
: >"$fixtures/requests"
install_release spotsh spotsh microvm-ssh-proxy </dev/null
[ "$(wc -l <"$fixtures/requests")" = 1 ]
