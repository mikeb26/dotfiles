# General aliases.

if [ "$MYOS" = "OpenBSD" ]
then
    LS=gls
    alias watch=gnuwatch
else
    LS=ls
fi

# enable color support of ls & grep
if [ -x /usr/bin/dircolors ]; then
    test -r ~/.dircolors && eval "$(dircolors -b ~/.dircolors)" || eval "$(dircolors -b)"
    alias ls='$LS -F --color=auto'
    alias dir='$LS -alhF --color=auto'

    alias grep='grep --color=auto'
    alias fgrep='grep -F --color=auto'
    alias egrep='grep -E --color=auto'
else
    alias ls='$LS -F'
    alias dir='$LS -alF'
    alias fgrep='grep -F'
    alias egrep='grep -E'
fi

# Colorize man pages & bold/underlined text using Ghostty's 16-color palette
export LESS_TERMCAP_mb=$'\e[1;31m'     # Blinking -> Ayu bold coral-red
export LESS_TERMCAP_md=$'\e[1;34m'     # Bold (headings/flags) -> IR Black sky blue (#96cafe)
export LESS_TERMCAP_me=$'\e[0m'        # End mode
export LESS_TERMCAP_so=$'\e[0;30;43m'  # Standout/search highlight -> Black on pastel yellow (#ffffb6)
export LESS_TERMCAP_se=$'\e[0m'        # End standout
export LESS_TERMCAP_us=$'\e[1;32m'     # Underline (arguments/vars) -> IR Black soft green (#a8ff60)
export LESS_TERMCAP_ue=$'\e[0m'        # End underline
export GROFF_NO_SGR=1                  # Ensures Debian 13's groff uses these colors in man pages

# files and processes
alias cp='cp -p --sparse=always'
alias ps='ps -e -o euser,pid,ppid,ni,pcpu,pmem,psr,stat,wchan,comm --sort=-pcpu,-pmem'
alias psh='ps | head -$(( $LINES - 1 ))'
alias psme='ps | egrep $LOGNAME\|EUSER'
alias l='cat ~/.bash_history | grep'
alias tailf='tail --follow=name --retry -f'
alias psfd='lsof'
alias fdps='lsof'
alias du='du -cshx'
df() { command df -h "$@" | grep -v -e loop -e tmpfs -e udev; }
alias top='htop'
alias iotop='sudo iotop'
alias iostat='iostat -cdmy 2'
alias dmesg='sudo dmesg'
alias strings='strings -a'
alias fdisk='gdisk'
alias unrar='unrar x'
alias cores='find . -type f -name \*core\*'
alias rmcores='find . -type f -name \*core\* -exec rm -f {} \;'

# avoid bash's built-in time which is too trivial
alias time='/usr/bin/time -f "\nElapsedTime: %E\nCPU: %P\nUserTime: %U seconds\nSysTime: %S seconds\nConextSwitchesInvoluntary: %c\nContextSwitchesVoluntary: %w\nPageFaultMajor: %F\nPageFaultMinor: %R\n"'

alias date='date +"%a %b %e %l:%M%P"'

# storage
alias zfsls="printf 'POOLS:\n-----------------\n' && zpool list -v && printf '\nDATASETS:\n-----------------\n' && zfs list -t all -o name,used,avail,compression,atime,relatime,encryption,logbias,sync,mountpoint,mounted"
alias zvol='zpool'
alias raidls="sudo mdadm  -Q -D /dev/md/0"
alias lsraid="sudo mdadm --query --detail --verbose /dev/md0"

# typos
alias grpe='grep'
alias sl='ls'

# programming
alias godoc='go doc'

# Open the command center with bare codex. Pass prompts and commands through.
if type -P codex >/dev/null; then
    codex()
    {
        [ "$#" -eq 0 ] && set -- agents
        command codex "$@"
    }
fi

# apps
# pdf FILE...: open in the desktop's PDF viewer. Set the viewer once with
# xdg-mime (Okular on Qt desktops like LXQt):
#   xdg-mime default org.kde.okular.desktop application/pdf
pdf() { local f; for f in "$@"; do xdg-open "$f"; done; }
alias kpdf='pdf'
alias acroread='pdf'
alias okular='pdf'
alias screenshot='scrot `mktemp /tmp/screenshot.XXX.png` && ls -al /tmp/screenshot*.png'
# tmux, also as screen and byobu: with no arguments, attach to the
# session "main", or start it.
tmux() { if [ $# -eq 0 ]; then command tmux new-session -A -s main; else command tmux "$@"; fi; }
alias screen='tmux'
alias byobu='tmux'
# rip [TITLE]: copy a DVD title (default 1) to rip.vob. mpv lists the
# titles when it opens the disc. Encrypted DVDs need libdvdcss: install
# Debian's libdvd-pkg.
rip() { mpv --dvd-device=/dev/sr0 --dvd-angle=1 --stream-dump=rip.vob "dvd://${1:-1}"; }
# Firefox is Mozilla's package (see packages.sh), so the command is
# firefox. On hammer it runs as the separate web user.
if [ "$HOST" = "hammer" ] && [ "$USER" = "mbrown" ]
then
    alias firefox='ssh -X web@localhost firefox'
fi

# remote desktop and screen lock
alias users="who | cut -f1 -d ' ' | sort | uniq"
# rd HOST [FREERDP-OPTIONS]: Windows remote desktop (Debian: freerdp3-x11)
rd() { xfreerdp3 /size:1024x1024 /u:administrator /v:"$1" "${@:2}"; }
alias lockscr='xdg-screensaver lock'
