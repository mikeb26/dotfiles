# Tab completion. bash-completion also defines __git_ps1 for the prompt.

if ! shopt -oq posix; then
    if [ -f /usr/share/bash-completion/bash_completion ]; then
        . /usr/share/bash-completion/bash_completion
    elif [ -f /etc/bash_completion ]; then
        . /etc/bash_completion
    fi
fi

for __aws_completer in "$(command -v aws_completer)" /usr/libexec/aws_completer; do
    if [ -x "$__aws_completer" ]; then
        complete -C "$__aws_completer" aws
        break
    fi
done
unset __aws_completer

if [ -f ~/.config/bashgpt/bashgpt_autocomplete.sh ]; then
    . ~/.config/bashgpt/bashgpt_autocomplete.sh
fi
