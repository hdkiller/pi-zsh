# Transcript logging plan

## Goal

Allow prompts like:

```zsh
## fix error above
```

by attaching not only recent commands, but also their recent terminal output.

## Constraint

Plain zsh does not reliably expose terminal emulator scrollback. So `pi-zsh` must capture shell activity itself.

## Prototype approach

Use zsh hooks plus shell-level tee logging:

- `preexec` emits a `command_start` marker
- `precmd` emits a `command_end` marker with exit status
- shell stdout/stderr are mirrored to a raw transcript log file
- recent command blocks are reconstructed from markers + raw output

## Tradeoffs

Pros:
- works in plain zsh
- portable enough for prototype
- captures real command output from this shell session

Cons:
- prompt redraw/control sequences may appear in raw log
- interactive full-screen programs may be noisy
- output boundaries are heuristic around markers

## Files

- `.pi-zsh/session.jsonl` — structured markers and metadata
- `.pi-zsh/raw.log` — mirrored terminal output for this shell session

## Request attachment strategy

Attach to the helper:

- recent commands
- last failed command
- recent transcript blocks
- a capped output budget

## Near-term prototype rules

- only attach the last 3 command blocks
- cap each block to a few KB
- prefer the most recent failed command when available
- keep raw logging opt-in for dev shells first
