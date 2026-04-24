# pi-zsh Agent Notes

This directory is for the zsh integration prototype that turns `## `-prefixed shell input into a `pi` agent workflow.

## Read first

- `README.md`
- `SESSION_START.md`
- `SESSION_PROMPT.md`
- `pi-zsh.plugin.zsh`
- `bin/pi-zsh-agent`

## Primary goal

Build a stellar developer experience for starting and iterating on the zsh integration.

## Current implementation shape

- `pi-zsh.plugin.zsh` intercepts zsh `accept-line`
- `bin/pi-zsh-agent` consumes request JSON on stdin and returns response JSON on stdout
- helper now prefers persistent background `pi --mode rpc` sessions per shell session
- `bin/pi-zsh-rpc-manager.py` manages the background RPC process lifecycle
- transcript blocks are attached from shell-captured output
- current UX supports a subtle `## thinking...` state plus single-key `y/e/n`
- docs are present for launching a new session in this folder

## Development priorities

1. keep the shell integration simple and reliable
2. make the session bootstrap experience obvious
3. preserve room for later terminal attachment / scrollback support
4. prefer safe, reviewable command suggestions over auto-execution

## Suggested conventions

- Treat `## ` as agent mode trigger
- Keep `### ` or similar variants for richer context later if useful
- Use the structured JSON contract in `docs/PROTOCOL.md`
- Prefer persistent `pi --mode rpc` as the default architecture
- Keep the terminal styling subtle and shell-native rather than building a heavy TUI inside zsh

## When making changes

- keep docs updated alongside code
- if behavior changes, update `SESSION_START.md` and `SESSION_PROMPT.md`
- if new files are added, mention them here so the next session can find them quickly
