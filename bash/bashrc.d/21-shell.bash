# History and shell options.

# don't put duplicate lines in the history.
# See bash(1) for more options
HISTCONTROL=ignoredups:erasedups
HISTSIZE=10000 # for setting history length see HISTSIZE and HISTFILESIZE in bash(1)
HISTFILESIZE=524272
shopt -s histappend # append to the history file, don't overwrite it
shopt -s cmdhist # save multiline commands as 1 in the history

unset MAILCHECK # Tell bash to shuttup when new mail arrives

# check the window size after each command and, if necessary,
# update the values of LINES and COLUMNS.
shopt -s checkwinsize
# If set, the pattern "**" used in a pathname expansion context will
# match all files and zero or more directories and subdirectories.
#shopt -s globstar
umask u=rwx,g=rx,o=rx # Set Default File Rights
set -b # Tell bash to immediately tell me when stuff dies
shopt -s cdspell # allow spelling errors in cd
shopt -s huponexit # tell everyone to quit if bash dies
shopt -s cdable_vars # allow variables in cd command
shopt -s direxpand # expand directory names during tab completion

# enable core files
ulimit -c unlimited
# as many open files as the hard limit allows
ulimit -S -n "$(ulimit -H -n)"

# make less more friendly for non-text input files, see lesspipe(1)
[ -x /usr/bin/lesspipe ] && eval "$(SHELL=/bin/sh lesspipe)"
