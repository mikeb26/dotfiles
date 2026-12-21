# Host summary, printed when the shell is ready (see 99-sysinfo.bash).
# It starts here, in the background, so its network lookups overlap
# the rest of startup.

function celsius_to_fahrenheit()
{
    if [[ $# -ne 1 ]]; then
        echo "Usage: celsius_to_fahrenheit <temperature_in_celsius>"
        return 1
    fi

    celsius=$1
    fahrenheit=$(echo "scale=1; $celsius * 9 / 5 + 32" | bc)
    echo "$fahrenheit"
}

function sysinfo()
{
    weatherFile=$(mktemp /tmp/weather.XXXXXX)
    pubIpFile=$(mktemp /tmp/public.XXXXXX)

    local weatherPid pubIpPid
    curl --max-time 5 'https://wttr.in/Boston?format=2' >$weatherFile 2>/dev/null &
    weatherPid=$!
    curl --max-time 5 -s https://api.ipify.org >$pubIpFile 2>/dev/null &
    pubIpPid=$!

    usedMem=$(free -h | grep "Mem:" | awk '{print $3}')
    usedMem=$(echo $usedMem | sed 's/Gi//')
    totMem=$(free -h | grep "Mem:" | awk '{print $2}')
    totMem=$(echo $totMem | sed 's/Gi//')
    memPct=$(echo "scale=2; $usedMem * 100 / $totMem" | bc)
    cpuPctUsed=$(mpstat 1 1 | awk '/Average/ { print 100 - $12"%"}')
    cpuName=$(grep 'model name' /proc/cpuinfo | head -1 | cut -f2 -d':')
    cpuName=$(echo $cpuName)
    cpuBrand=$(echo $cpuName | cut -f1 -d' ')
    sensorKey='Package id 0'
    if [[ "$cpuBrand" == "AMD" ]]
    then
        sensorKey=Tctl
    fi
    cpuTempC=$(sensors 2>/dev/null | grep "$sensorKey" | cut -f2 -d'+' | cut -f1 -d' ' | sed 's/°.*//')
    cpuTempF=
    [ -n "$cpuTempC" ] && cpuTempF="$(celsius_to_fahrenheit $cpuTempC)°F"
    privIp=$(ip addr | grep inet | grep -v inet6 | grep -v 127 | grep -v 172 | head -1 | cut -f1 -d'/' | sed 's/.*inet //')
    hName=$(hostname -f)
    osStr=$(cat /etc/issue | sed 's/ \\n//' | sed 's/ \\l//')
    kernVer=$(uname -r)
    # Newest kernel image in /boot; if it sorts above the running one,
    # an upgrade was installed and a reboot is needed to use it.
    newKernVer=$(command ls /boot/vmlinuz-* 2>/dev/null | sed 's|.*/vmlinuz-||' | sort -V | tail -1)
    if [[ -n "$newKernVer" && "$newKernVer" != "$kernVer" &&
          "$(printf '%s\n' "$kernVer" "$newKernVer" | sort -V | tail -1)" == "$newKernVer" ]]
    then
        kernStr="kernel-$kernVer, REBOOT NEEDED for kernel-$newKernVer"
    else
        kernStr="kernel-$kernVer"
    fi
    dateStr=$(/usr/bin/date +'%a %b %e %l:%M%P %Z %Y')
    uptimeStr=$(uptime -p)
    storStr=$(command df -h | grep -v loop | grep -v tmpfs | grep -v udev | grep -v efivarfs | sed 's/^/          /')

    wait $weatherPid $pubIpPid

    weather=$(cat $weatherFile | cut -f2 -d:)
    pubIp=$(cat $pubIpFile)

    echo ""
    echo "       Host:   $hName (priv:$privIp pub:$pubIp)"
    echo "       OS:     $osStr ($kernStr)"
    echo "       Date:   $dateStr"
    echo "       Uptime: $uptimeStr"
    echo "       CPU:"
    echo "         Name: $cpuName"
    echo "         Util: $cpuPctUsed"
    [ -n "$cpuTempF" ] && echo "         Temp: $cpuTempF"
    echo "       Mem:"
    echo "         Total: ${totMem}GiB"
    echo "         Used:  ${usedMem}GiB (${memPct}%)"
    echo "       Storage:"
    echo "$storStr"
    echo "       Weather: $weather"
    echo ""

    rm -f $weatherFile $pubIpFile
}

sysinfoFile=$(mktemp /tmp/sysinfo.XXXXXX)
sysinfo >$sysinfoFile 2>&1 &
