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

# Load the large completion script only on the first Tab. Returning 124
# tells bash to retry with the completion that Codex just installed.
if type -P codex >/dev/null; then
    __load_codex_completion()
    {
        complete -r codex
        # shellcheck source=/dev/null
        . <(command codex completion bash)
        return 124
    }
    complete -F __load_codex_completion codex
fi

if [ -f ~/.config/bashgpt/bashgpt_autocomplete.sh ]; then
    . ~/.config/bashgpt/bashgpt_autocomplete.sh
fi
