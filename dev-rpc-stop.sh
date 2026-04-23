#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
runtime_dir="${PI_ZSH_RUNTIME_DIR:-$script_dir/.pi-zsh-runtime}"
session_id="${1:-}"

if [[ -z "$session_id" ]]; then
  echo "usage: $0 <session-id>" >&2
  exit 1
fi

socket_path="$runtime_dir/${session_id}.sock"
if [[ ! -S "$socket_path" ]]; then
  echo "socket not found: $socket_path" >&2
  exit 1
fi

python3 "$script_dir/bin/pi-zsh-rpc-manager.py" send --socket "$socket_path" --payload '{"manager_action":"stop"}'
