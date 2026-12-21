# Warn about system settings that need fixing.

# warn if dropbox isn't started, except on these hosts (hostname -s)
dropboxSkipHosts=()
if [[ " ${dropboxSkipHosts[*]} " != *" $HOST "* ]]
then
    if [ -x "/usr/bin/dropbox" ]
    then
        DROPSTS=`/usr/bin/dropbox status`
        if [ "$DROPSTS" = "Dropbox isn't running!" ]
        then
            echo "Warning: $DROPSTS"
        fi
    else
        echo "dropbox not installed"
    fi
fi

# warn about kernel settings (75-sysctl.bash)
sysctlcheck

# warn if the credentials file is readable by others
if [ -f ~/.bash_creds ] && [ -n "$(find ~/.bash_creds -perm /077)" ]
then
    echo "Warning: ~/.bash_creds is readable by others. Run: chmod 600 ~/.bash_creds"
fi
