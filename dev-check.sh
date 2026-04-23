#!/usr/bin/env bash
set -euo pipefail

# Quick checks for pi-zsh development.
# Usage:
#   ./dev-check.sh

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

printf 'checking zsh syntax...\n'
zsh -n "$script_dir/pi-zsh.plugin.zsh"

printf 'checking helper syntax...\n'
bash -n "$script_dir/bin/pi-zsh-agent"
bash -n "$script_dir/start-session.sh"
bash -n "$script_dir/dev-zsh.sh"
bash -n "$script_dir/dev-agent.sh"
bash -n "$script_dir/dev-rpc-stop.sh"
python3 -m py_compile "$script_dir/bin/pi-zsh-rpc-manager.py"

printf 'checking mock helper output...\n'
PI_ZSH_AGENT_MODE=mock "$script_dir/dev-agent.sh" "list all files" >/dev/null

echo 'ok'
