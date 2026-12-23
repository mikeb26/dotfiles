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
    https://api.github.com/repos/*/releases/latest)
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
grep -q 'Pulumi .*pulumi/releases/latest' "$work/log"
test_arch=arm64 ./packages.sh -n >"$work/log"
for project in spotsh chesstools bashgpt; do
    grep -q "Skipped $project .*arm64" "$work/log"
done
grep -q 'Would install or update Pulumi' "$work/log"
test_arch=riscv64 ./packages.sh -n >"$work/log"
grep -q 'Skipped Pulumi .*riscv64' "$work/log"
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

install_pulumi()
{
    bash -c '
        . ./packages.sh -n >/dev/null
        dry_run=
        setup_pulumi
    '
}

# pulumi_release TAG PLUGIN: a release for both architectures
pulumi_release()
{
    local tag=$1 plugin=$2 cpu name sum
    for cpu in x64 arm64; do
        rm -rf "$work/pulumi"
        mkdir "$work/pulumi"
        printf '#!/bin/bash\n# %s\necho %s\n' "$cpu" "$tag" >"$work/pulumi/pulumi"
        echo "$tag" >"$work/pulumi/$plugin"
        chmod +x "$work/pulumi/"*
        name=pulumi-$tag-linux-$cpu.tar.gz
        tar -C "$work" -czf "$fixtures/$name" pulumi
        sum=$(sha256sum <"$fixtures/$name")
        printf '{"name":"%s","browser_download_url":"https://example.test/%s","digest":"sha256:%s"}\n' \
            "$name" "$name" "${sum%% *}"
    done | jq -s --arg tag "$tag" '{tag_name:$tag, assets:.}' >"$fixtures/pulumi.json"
}

pulumi_bin=$HOME/.pulumi/bin
pulumi_release v3.1.0 pulumi-language-old
install_pulumi <<<n
[ ! -e "$HOME/.pulumi" ]
install_pulumi <<<y
[ "$("$pulumi_bin/pulumi" version)" = v3.1.0 ]
grep -q x64 "$pulumi_bin/pulumi"
: >"$fixtures/requests"
install_pulumi </dev/null
[ "$(wc -l <"$fixtures/requests")" = 1 ]

# A corrupt archive or a missing digest must leave the installation intact.
pulumi_release v3.2.0 pulumi-language-new
echo corrupt >>"$fixtures/pulumi-v3.2.0-linux-x64.tar.gz"
if install_pulumi <<<y >"$work/log" 2>&1; then exit 1; fi
grep -q 'pulumi.tar.gz: FAILED' "$work/log"
[ "$("$pulumi_bin/pulumi" version)" = v3.1.0 ]
[ -e "$pulumi_bin/pulumi-language-old" ]
[ -z "$(find "$HOME/.pulumi" -name '.install.*')" ]
jq '.assets[].digest = null' "$fixtures/pulumi.json" >"$work/pulumi.json"
mv "$work/pulumi.json" "$fixtures/pulumi.json"
if install_pulumi <<<y >"$work/log" 2>&1; then exit 1; fi
grep -q 'Missing download or SHA-256' "$work/log"

# An upgrade replaces Pulumi's files and keeps anything else.
touch "$pulumi_bin/other"
pulumi_release v3.2.0 pulumi-language-new
test_arch=arm64 install_pulumi <<<y
[ "$("$pulumi_bin/pulumi" version)" = v3.2.0 ]
grep -q arm64 "$pulumi_bin/pulumi"
[ -x "$pulumi_bin/pulumi-language-new" ]
[ ! -e "$pulumi_bin/pulumi-language-old" ]
[ -e "$pulumi_bin/other" ]
[ -z "$(find "$HOME/.pulumi" -name '.install.*')" ]
