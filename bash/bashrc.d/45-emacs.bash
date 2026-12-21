# Emacs: load the `emacs` shell function from the Emacs config, which
# reuses the running Emacs, and use the same file as $EDITOR. It is found
# where the Emacs config was copied (~/.emacs.d), or beside this
# directory in the repository.

for __emacs_bash in ~/.emacs.d/emacs.bash "${BASHRC_D%/*}/../emacs/emacs.bash"; do
    if [ -r "$__emacs_bash" ]; then
        . "$__emacs_bash"
        [ -x "$__emacs_bash" ] && export EDITOR=$(readlink -f "$__emacs_bash")
        break
    fi
done
unset __emacs_bash

alias vi='/usr/bin/emacs -nw'
alias vim='/usr/bin/emacs -nw'
