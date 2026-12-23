# Open the command center with bare codex. Pass prompts and commands through.
if type -P codex >/dev/null; then
    codex()
    {
        [ "$#" -eq 0 ] && set -- agents
        command codex "$@"
    }
fi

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
