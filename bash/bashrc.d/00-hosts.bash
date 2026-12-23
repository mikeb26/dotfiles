# Shared by Bash, install.sh and packages.sh. Match whole short hostnames,
# ignoring case and the domain. The account running the script is irrelevant.
root_hosts=(hammer mouse sati vishnu)

if ! HOST=$(uname -n) || [ -z "${HOST%%.*}" ]; then
    HOST=
    echo "Cannot determine this machine's hostname." >&2
    return 1
fi
export HOST=${HOST%%.*}

is_root_host()
{
    [[ " ${root_hosts[*]} " == *" ${HOST,,} "* ]]
}
