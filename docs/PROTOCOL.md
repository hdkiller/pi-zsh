# pi-zsh protocol

This file defines the first structured contract between zsh and the `pi-zsh-agent` helper.

## Request JSON

The zsh plugin sends one JSON object to the helper on stdin.

```json
{
  "version": 1,
  "mode": "shell-agent",
  "session_id": "shell-123",
  "cwd": "/Users/me/project",
  "prompt": "list all files",
  "history": ["git status", "ls"],
  "git": {
    "branch": "main",
    "is_repo": true
  }
}
```

## Request fields

- `version` — protocol version
- `mode` — currently `shell-agent`
- `session_id` — stable shell session identifier
- `cwd` — current working directory
- `prompt` — the user intent after stripping the `## ` prefix
- `history` — recent shell commands, oldest to newest
- `git` — optional git metadata

## Response JSON

The helper prints exactly one JSON object to stdout.

```json
{
  "ok": true,
  "version": 1,
  "session_id": "shell-123",
  "action": "suggest",
  "command": "find . -type f | sort",
  "explanation": "Lists files recursively and sorts the output.",
  "risk": "low",
  "source": "mock"
}
```

## Response fields

### Success

- `ok` — `true`
- `version` — protocol version
- `session_id` — echoed from request
- `action` — one of:
  - `suggest`
  - `ask`
  - `noop`
- `command` — shell command suggestion when `action=suggest`
- `explanation` — short explanation for the suggestion
- `risk` — `low`, `medium`, or `high`
- `source` — `mock`, `pi-json`, later `pi-rpc`
- `question` — required when `action=ask`

### Error

```json
{
  "ok": false,
  "version": 1,
  "session_id": "shell-123",
  "error": "pi invocation failed",
  "source": "pi-json"
}
```

## Design rules

- stdout is reserved for the single response JSON object
- stderr is reserved for logs and debug output
- malformed input should return structured error JSON when possible
- the helper should never print decorative output to stdout

## Near-term plan

1. support `mock` mode for reliable UX testing
2. support `pi-json` mode for one-shot real runs
3. support `pi-rpc` mode for persistent sessions
