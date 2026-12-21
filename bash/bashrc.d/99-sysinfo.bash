# Print the host summary started in 20-sysinfo.bash.

wait # sysinfo
cat $sysinfoFile

rm -f $sysinfoFile
