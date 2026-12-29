#!/bin/bash
# emacs: one Emacs per desktop session.
#
# Source this from ~/.bashrc, from wherever it is installed, e.g.:
#   . ~/.emacs.d/emacs.bash
#
# Run it as a program to use it as $EDITOR, e.g.:
#   export EDITOR=~/.emacs.d/emacs.bash
#
# In a graphical session, `emacs [FILES]` reuses the running Emacs or
# starts one in the background with two side-by-side frames. Emacs shows
# the first file on the left and the second on the right. With no files,
# it brings the current frame to the front.
#
# With -nw (or -t, --batch, -Q, -q, --daemon), or with no X/Wayland
# display, it runs a separate Emacs in this terminal as usual.

emacs() {
    local arg
    for arg in "$@"; do
        case $arg in
            -nw|-t|--no-window-system|-batch|--batch|-Q|-q|--daemon*|--fg-daemon*)
                command emacs "$@"
                return
                ;;
        esac
    done

    if [ -z "$DISPLAY$WAYLAND_DISPLAY" ]; then
        command emacs "$@"
        return
    fi

    if emacsclient --eval t >/dev/null 2>&1; then
        if [ $# -eq 0 ]; then
            emacsclient --no-wait --eval '(select-frame-set-input-focus (selected-frame))' >/dev/null
        else
            emacsclient --no-wait "$@"
        fi
    else
        (command emacs "$@" >/dev/null 2>&1 &)
    fi
}

# As $EDITOR, edit FILES and wait until done: in the running Emacs, which
# comes to the front (finish with C-x #), or else in this terminal.
if [ "${BASH_SOURCE[0]}" = "$0" ]; then
    if [ -n "$DISPLAY$WAYLAND_DISPLAY" ] && emacsclient --eval t >/dev/null 2>&1; then
        exec emacsclient "$@"
    fi
    exec emacs -nw "$@"
fi
