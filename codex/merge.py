"""Print config.toml with the selected Codex and ChatGPT preferences applied."""

import json
import sys
import tomllib
from pathlib import Path

try:
    import tomlkit
except ImportError:
    tomlkit = None


def settings_for(source, dest, current):
    settings = source.read_bytes().decode()
    if source.name != "squash-hook.toml":
        return settings

    # Codex keys approvals by absolute path and both zero-based indices.
    # Only the standard handler matches the reviewed hash. Leave customized
    # registrations and hooks disabled in /hooks under local control.
    path = dest.with_name("hooks.json").resolve()
    handler = {
        "type": "command",
        "command": '"$HOME/.local/bin/ai-squash-skill-hook" hook',
        "statusMessage": "Validate squash requests",
    }
    groups = json.loads(path.read_bytes())["hooks"]["UserPromptSubmit"]
    for i, group in enumerate(groups):
        for j, hook in enumerate(group["hooks"]):
            if hook != handler:
                continue
            key = f"{path}:user_prompt_submit:{i}:{j}"
            state = current.get("hooks", {}).get("state", {}).get(key, {})
            if state.get("enabled") is False:
                return ""
            return f"[hooks.state.{json.dumps(key, ensure_ascii=False)}]\n{settings}"
    return ""


def merge(config, settings):
    changed = False
    for key, value in settings.items():
        if key in config and isinstance(value, dict):
            if not isinstance(config[key], dict):
                sys.exit(f"  Cannot merge settings into {key}, expected a TOML table")
            changed |= merge(config[key], value)
        elif config.get(key) != value:
            # A section header inside dotted keys would put the following
            # keys under the wrong section. Keep new subtables inline there.
            if (
                isinstance(value, dict)
                and tomlkit is not None
                and isinstance(config, tomlkit.items.Table)
                and config.is_super_table()
            ):
                inline = tomlkit.inline_table()
                inline.update(value)
                value = inline
            config[key] = value
            changed = True
    return changed


dest, *sources = map(Path, sys.argv[1:])
try:
    original = dest.read_bytes().decode() if dest.exists() else ""
    expected = tomllib.loads(original)
    settings = "\n".join(settings_for(source, dest, expected) for source in sources)
    preferences = tomllib.loads(settings)
    changed = merge(expected, preferences)
except ValueError:
    sys.exit("  Invalid TOML in config.toml")

# A first install and a no-op need only the standard library.
if not original:
    result = settings
elif not changed:
    result = original
else:
    # Preserve comments and formatting, including in tables we don't manage.
    if tomlkit is None:
        sys.exit("  Merging existing settings needs python3-tomlkit. Run ./packages.sh")
    # Plain dicts let tomlkit match the existing table style, even inline.
    try:
        config = tomlkit.parse(original)
        merge(config, preferences)
        result = config.as_string()
        valid = tomllib.loads(result) == expected
    except (tomlkit.exceptions.TOMLKitError, ValueError):
        valid = False
    if not valid:
        sys.exit("  Could not preserve the other settings in config.toml")

sys.stdout.buffer.write(result.encode())
