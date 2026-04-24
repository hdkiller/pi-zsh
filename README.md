# pi-zsh

A proposed zsh integration for `pi` that turns a `## `-prefixed line into an agent-assisted shell workflow.

## Goal

When the user types a line like:

```zsh
## Update all pages
```

and presses Enter, zsh should:

1. intercept the line before execution
2. package context from the current shell session
3. hand that context to `pi`
4. let `pi` propose shell commands
5. allow the user to accept, reject, or continue the conversation

## Non-goals for the first pass

- full terminal scrollback capture
- terminal emulator integration
- automatic command execution without review

## First-pass context to send to pi

- current working directory
- current buffer / prompt line
- recent shell history
- optional git status
- optional selected terminal text, if available later

## Suggested interaction model

- `## ...` = agent mode
- `### ...` = agent mode + include more context
- `##? ...` = ask for explanation only

## Running with actual pi

For the real agent path, use:

```bash
./dev-zsh.sh --actual-pi
```

The helper defaults to `PI_ZSH_AGENT_MODE=auto`, which prefers persistent `pi-rpc` when the `pi` binary is available and falls back to `mock` otherwise.

## Current UX

Today the shell flow works like this:

1. type `## your prompt`
2. zsh intercepts it
3. pi-zsh attaches recent shell history and transcript blocks
4. a persistent background `pi --mode rpc` session handles the request
5. the terminal shows a subtle `## thinking...` status
6. the reply renders as a compact secondary prompt block
7. press `y`, `e`, or `n` as a single key — no Enter required

Known rough edge: the original typed prompt can still visually leak in some redraw situations.

## Files

- `pi-zsh.plugin.zsh` — zsh hook / widget entry point
- `bin/pi-zsh-agent` — JSON helper that turns shell context into a structured response
- `bin/pi-zsh-rpc-manager.py` — persistent background `pi --mode rpc` manager
- `dev-zsh.sh` — launch a fresh interactive zsh with the extension loaded
- `dev-agent.sh` — send a sample JSON request to the helper
- `dev-rpc-stop.sh` — stop a background RPC session by shell session id
- `dev-check.sh` — quick syntax checks for the dev scripts and plugin
- `docs/ARCHITECTURE.md` — headless zsh + pi architecture notes
- `docs/PROTOCOL.md` — request/response JSON contract
- `docs/TODO.md` — current implementation checklist

## Next steps

1. improve zsh redraw so the original typed prompt no longer leaks
2. add explicit background session controls like status / stop / reset
3. keep transcript attachment useful but bounded
4. handle `action=ask` as a true multi-turn shell interaction
5. explore terminal attachment strategies beyond shell-captured transcript blocks
