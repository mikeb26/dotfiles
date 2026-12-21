# Kernel settings this machine should have. 80-checks.bash warns about
# any that are missing, and install.sh sysctl reads this file to set them.

# KEY=VALUE must match exactly; KEY>=VALUE means at least VALUE.
sysctlWanted=(
    'kernel.core_pattern=core.%e.%p'   # cores in the current directory
    'kernel.sysrq=1'                   # all magic SysRq keys
    'kernel.panic=10'                  # reboot 10 seconds after a panic
    'fs.inotify.max_user_watches>=600000'
)

# sysctlcheck: warn about kernel settings in sysctlWanted that are not
# saved in sysctl.d (so lost at boot) or not in effect now.
function sysctlcheck()
{
    local kind key val now fix=0
    while read -r kind key val now; do
        fix=1
        if [ $kind = saved ]; then
            echo "Warning: '$key = $val' is not saved in /etc/sysctl.d"
        else
            echo "Warning: $key is ${now:-unset}, should be $val"
        fi
    done < <(__sysctl_problems)

    if [ $fix = 1 ]; then
        echo "  To fix, run in the dotfiles repository:  ./install.sh sysctl"
    fi
}

# __sysctl_problems: print a line for each setting that is wrong:
#   saved KEY VALUE        not saved in sysctl.d, or saved differently
#   live KEY VALUE NOW     NOW is in effect instead
function __sysctl_problems()
{
    local want key op val live saved
    local config=$(systemd-analyze cat-config sysctl.d 2>/dev/null)

    for want in "${sysctlWanted[@]}"; do
        if [[ $want == *'>='* ]]; then
            key=${want%%>=*} op='>=' val=${want#*>=}
        else
            key=${want%%=*} op='=' val=${want#*=}
        fi
        live=$(cat "/proc/sys/${key//.//}" 2>/dev/null)
        # the last assignment in sysctl.d order wins
        saved=$(printf '%s\n' "$config" |
                    sed -n "s/^-\{0,1\}${key//./\\.}[[:space:]]*=[[:space:]]*//p" |
                    tail -1)

        __sysctl_ok "$saved" "$op" "$val" || echo "saved $key $val"
        __sysctl_ok "$live" "$op" "$val" || echo "live $key $val $live"
    done
}

# __sysctl_ok VALUE OP WANTED: compare numbers as numbers (sysctl.d may
# write them in hex), anything else as text.
function __sysctl_ok()
{
    local num='^(0x[0-9a-fA-F]+|[0-9]+)$'
    if [[ $1 =~ $num && $3 =~ $num ]]; then
        if [ "$2" = '>=' ]; then
            (( $1 >= $3 ))
        else
            (( $1 == $3 ))
        fi
    else
        [ "$1" = "$3" ]
    fi
}
