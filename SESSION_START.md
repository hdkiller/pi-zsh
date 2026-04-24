# Starting a pi session in pi-zsh/

Use this folder when continuing the zsh integration work for `pi`.

## What this project is

A zsh extension prototype that turns lines beginning with `## ` into agent-assisted shell workflows.

## Current files

- `README.md` — project overview
- `SESSION_START.md` — folder bootstrap notes
- `SESSION_PROMPT.md` — prompt for a new coding session
- `AGENT.md` — folder-specific agent instructions
- `pi-zsh.plugin.zsh` — zsh hook prototype with JSON helper calls
- `bin/pi-zsh-agent` — JSON helper with `mock`, `pi-json`, and persistent `pi-rpc` modes
- `bin/pi-zsh-rpc-manager.py` — background RPC manager for per-shell pi sessions
- `dev-zsh.sh` — launch a fresh interactive zsh with the extension loaded
- `dev-agent.sh` — send a sample JSON request to the helper
- `dev-check.sh` — quick syntax checks
- `docs/ARCHITECTURE.md` — headless integration plan
- `docs/PROTOCOL.md` — request/response schema

## Recommended next session goal

Polish the persistent RPC shell UX:

1. user types `## something`
2. zsh intercepts Enter
3. context is gathered into request JSON
4. helper routes the prompt through the background RPC session
5. zsh shows `## thinking...`
6. zsh prints the suggested command and explanation
7. user can accept, edit, or reject it with a single key

## Useful context to load

When starting a new agent session in this folder, load:

- `README.md`
- `pi-zsh.plugin.zsh`
- `bin/pi-zsh-agent`

## Suggested work items

- fix zsh redraw so the original typed `## ...` prompt does not leak visually
- add explicit `status` / `stop` / `reset` controls for the background RPC session
- keep a per-shell-session conversation ID and persistent pi session handle healthy across turns
- add a safe preview mode before command execution
- investigate whether `zle` hooks or a custom widget are best for the UX

## Notes

Terminal scrollback attachment is intentionally not implemented yet.
Start with shell-native context first, then add terminal attachment later.
