# A linked ~/.bashrc reads this directory directly on every host.
if [ -z "${HOST:-}" ] || is_root_host; then
    return 0
fi

# we run claude code and codex only in sandbox VMs, so nuke all the permissions checking
export CLAUDE_CODE_EVEN_MORE_DANGEROUSLY_SKIP_PERMISSIONS=1

if type -P codex >/dev/null; then
    # Open the command center with bare codex. Pass prompts and commands through.
    codex()
    {
        [ "$#" -eq 0 ] && set -- agents
        command codex "$@"
    }

    # Load the large completion script only on the first Tab. Returning 124
    # tells bash to retry with the completion that Codex just installed.
    __load_codex_completion()
    {
        complete -r codex
        # shellcheck source=/dev/null
        . <(command codex completion bash)
        return 124
    }
    complete -F __load_codex_completion codex
fi
