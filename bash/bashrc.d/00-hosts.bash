# Shared by Bash, install.sh and packages.sh. Match whole short hostnames,
# ignoring case and the domain. The account running the script is irrelevant.
root_hosts=(hammer mouse sati vishnu)

# Short hostname -> USB vendor:product of the pedal that sends left Ctrl.
declare -A foot_pedal_hosts=(
    [hammer]=3553:b001  # PCsensor FootSwitch
)

unset FOOT_PEDAL_ID
if ! HOST=$(uname -n) || [ -z "${HOST%%.*}" ]; then
    HOST=
    echo "Cannot determine this machine's hostname." >&2
    return 1
fi
export HOST=${HOST%%.*}

# Xsession runs in sh after the Bash login shell.
if [ -n "${foot_pedal_hosts[${HOST,,}]:-}" ]; then
    export FOOT_PEDAL_ID=${foot_pedal_hosts[${HOST,,}]}
fi

is_root_host()
{
    [[ " ${root_hosts[*]} " == *" ${HOST,,} "* ]]
}
