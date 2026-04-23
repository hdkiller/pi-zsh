#!/usr/bin/env bash
set -euo pipefail

# Send a sample JSON request to bin/pi-zsh-agent.
#
# Usage:
#   ./dev-agent.sh "list all files"
#   PI_ZSH_AGENT_MODE=pi-json ./dev-agent.sh "show git status"

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
prompt="${1:-list all files}"
session_id="pi-zsh-dev-$$"

PROMPT_VALUE="$prompt" SESSION_ID_VALUE="$session_id" CWD_VALUE="$script_dir" python3 - <<'PY' | "$script_dir/bin/pi-zsh-agent"
import json, os
print(json.dumps({
  "version": 1,
  "mode": "shell-agent",
  "session_id": os.environ["SESSION_ID_VALUE"],
  "cwd": os.environ["CWD_VALUE"],
  "prompt": os.environ["PROMPT_VALUE"],
  "history": ["pwd", "ls", "git status --short --branch"]
}))
PY
