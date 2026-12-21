# Environment for every bash. Print nothing here.

export EDITOR='emacs -nw' # 45-emacs.bash prefers emacs.bash in interactive shells
export PAGER="less"
export LESS="-R -X -F"
# UTF-8 text, but C rules otherwise: messages, dates and numbers as in
# LANG=C, and LC_COLLATE=C keeps sort order, ls order and regex ranges
# like [a-z] bytewise.
export LANG=C.UTF-8
export LC_COLLATE=C
export HOST=`hostname -s`
export MYOS="`uname -s`"
export TERMINAL=ghostty # default terminal for launchers
export GDBHISTFILE=~/.gdb_history
export AWS_REGION=us-east-2

# path_prepend/path_append DIR...: add each DIR that exists and isn't
# already in PATH, so re-sourcing ~/.bashrc doesn't grow PATH.
path_prepend()
{
    local dir
    for dir in "$@"; do
        [ -d "$dir" ] || continue
        case ":$PATH:" in *":$dir:"*) ;; *) PATH=$dir:$PATH ;; esac
    done
    export PATH
}

path_append()
{
    local dir
    for dir in "$@"; do
        [ -d "$dir" ] || continue
        case ":$PATH:" in *":$dir:"*) ;; *) PATH=$PATH:$dir ;; esac
    done
    export PATH
}

path_prepend "$HOME/python3.env/bin"
path_append "$HOME/bin" /usr/local/go/bin "$HOME/.pulumi/bin" \
    "$HOME/src/bopmatic/cli" "$HOME/.local/bin" /usr/local/dapr/.dapr/bin \
    "$HOME/src/bopmatic/servicerunner/cmd/protoc-gen-go-bopmatic" \
    "$HOME/src/bopmatic/servicerunner/cmd/pkgtool" "$HOME/go/bin"
