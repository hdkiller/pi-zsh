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

The helper defaults to `PI_ZSH_AGENT_MODE=auto`, which prefers `pi-json` when the `pi` binary is available and falls back to `mock` otherwise.

## Files

- `pi-zsh.plugin.zsh` — zsh hook / widget entry point
- `bin/pi-zsh-agent` — JSON helper that turns shell context into a structured response
- `dev-zsh.sh` — launch a fresh interactive zsh with the extension loaded
- `dev-agent.sh` — send a sample JSON request to the helper
- `dev-check.sh` — quick syntax checks for the dev scripts and plugin
- `docs/ARCHITECTURE.md` — headless zsh + pi architecture notes
- `docs/PROTOCOL.md` — request/response JSON contract

## Next steps

1. keep the zsh trigger + JSON helper loop stable
2. add an accept / edit / reject interaction in zsh
3. switch helper internals from mock / one-shot JSON mode to persistent RPC mode
4. keep a per-shell-session agent session
5. explore terminal attachment strategies
