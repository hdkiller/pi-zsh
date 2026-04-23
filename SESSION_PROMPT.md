# Session prompt for pi-zsh

You are working in the `pi-zsh/` folder on a zsh extension for `pi`.

Goal: make `## ...` on the command line trigger an agent-assisted workflow instead of executing as a shell command.

Read first:
- `README.md`
- `SESSION_START.md`
- `pi-zsh.plugin.zsh`
- `bin/pi-zsh-agent`

Focus on the first useful implementation:
- capture prompt line
- capture recent history
- pass context to pi
- return a suggested command for user approval

Keep the design shell-native for now. Do not require terminal emulator integration yet.
