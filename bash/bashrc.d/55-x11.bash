# X11: display toggle, and re-running the session's mouse setup.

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

# xmouse: set up the mouse, trackball and Caps Lock again, e.g. after
# plugging in a trackball. X session start does this once; the setup
# itself lives in ~/.xsessionrc (x11/xsessionrc in the repository).
function xmouse ()
{
    . ~/.xsessionrc
}
alias xi='xmouse'

# if we've ssh'd in, turn off DISPLAY by default
echo $SSH_TTY | fgrep -q '/dev/pts/'
if [ "$?" = "0" ]
then
    td
fi
