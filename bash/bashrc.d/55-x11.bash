# X11: display toggle, and re-running the session's input setup.

# td: toggle X display on and off for this shell
function td ()
{
    if [ "$DISPLAY" = "" ]
    then
	export DISPLAY=$_DISPLAY
	export _DISPLAY=""
        echo "X display on"
    else
	export _DISPLAY=$DISPLAY
	export DISPLAY=""
        echo "X display off"
    fi
}

# xmouse: repeat the login settings after plugging in a mouse,
# trackball or keyboard.
function xmouse ()
{
    # shellcheck source=x11/xsessionrc
    . ~/.xsessionrc
}
alias xi='xmouse'

# if we've ssh'd in, turn off DISPLAY by default
echo $SSH_TTY | fgrep -q '/dev/pts/'
if [ "$?" = "0" ]
then
    td
fi
