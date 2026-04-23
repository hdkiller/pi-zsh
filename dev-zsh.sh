#!/usr/bin/env bash
set -euo pipefail

# Start a fresh interactive zsh with the pi-zsh extension loaded.
#
# Usage:
#   ./dev-zsh.sh
#   ./dev-zsh.sh --dry-run
#   ./dev-zsh.sh --pi-json
#   ./dev-zsh.sh --actual-pi
#   ./dev-zsh.sh --debug
#
# In the shell, try:
#   ## hello world

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
plugin="$script_dir/pi-zsh.plugin.zsh"
helper="$script_dir/bin/pi-zsh-agent"

dry_run=0
debug=0
agent_mode="${PI_ZSH_AGENT_MODE:-auto}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)
      dry_run=1
      shift
      ;;
    --pi-json|--actual-pi)
      agent_mode="pi-json"
      shift
      ;;
    --debug)
      debug=1
      shift
      ;;
    *)
      echo "unknown arg: $1" >&2
      exit 1
      ;;
  esac
done

export PI_ZSH_HISTORY_LIMIT="${PI_ZSH_HISTORY_LIMIT:-20}"
export PI_ZSH_DEV_MODE=1
export PI_ZSH_PLUGIN_PATH="$plugin"
export PI_ZSH_AGENT_HELPER="$helper"
export PI_ZSH_AGENT_MODE="$agent_mode"
export PI_ZSH_PI_BIN="${PI_ZSH_PI_BIN:-pi}"
export PI_ZSH_PI_TIMEOUT="${PI_ZSH_PI_TIMEOUT:-45}"
export PI_ZSH_RUNTIME_DIR="${PI_ZSH_RUNTIME_DIR:-$script_dir/.pi-zsh-runtime}"
export PI_ZSH_DRY_RUN=0
export PI_ZSH_DEBUG=0
export PI_ZSH_TRANSCRIPT_ENABLED=1
export PI_ZSH_TRANSCRIPT_DIR="$script_dir/.pi-zsh"

if [[ $dry_run -eq 1 ]]; then
  export PI_ZSH_DRY_RUN=1
fi

if [[ $debug -eq 1 ]]; then
  export PI_ZSH_DEBUG=1
fi

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

cat > "$tmpdir/.zshrc" <<'EOF'
export PI_ZSH_PLUGIN_PATH="${PI_ZSH_PLUGIN_PATH}"
export PI_ZSH_AGENT_HELPER="${PI_ZSH_AGENT_HELPER}"
export PI_ZSH_AGENT_MODE="${PI_ZSH_AGENT_MODE}"
export PI_ZSH_HISTORY_LIMIT="${PI_ZSH_HISTORY_LIMIT}"
export PI_ZSH_DRY_RUN="${PI_ZSH_DRY_RUN}"
export PI_ZSH_DEBUG="${PI_ZSH_DEBUG}"
export PI_ZSH_PI_BIN="${PI_ZSH_PI_BIN}"
export PI_ZSH_PI_TIMEOUT="${PI_ZSH_PI_TIMEOUT}"
export PI_ZSH_RUNTIME_DIR="${PI_ZSH_RUNTIME_DIR}"
export PI_ZSH_TRANSCRIPT_ENABLED="${PI_ZSH_TRANSCRIPT_ENABLED}"
export PI_ZSH_TRANSCRIPT_DIR="${PI_ZSH_TRANSCRIPT_DIR}"
source "$PI_ZSH_PLUGIN_PATH"
echo "pi-zsh loaded from $PI_ZSH_PLUGIN_PATH"
echo "PI_ZSH_AGENT_HELPER=$PI_ZSH_AGENT_HELPER"
echo "PI_ZSH_AGENT_MODE=$PI_ZSH_AGENT_MODE"
echo "PI_ZSH_DRY_RUN=$PI_ZSH_DRY_RUN"
echo "PI_ZSH_DEBUG=$PI_ZSH_DEBUG"
echo "PI_ZSH_PI_BIN=$PI_ZSH_PI_BIN"
echo "PI_ZSH_PI_TIMEOUT=$PI_ZSH_PI_TIMEOUT"
echo "PI_ZSH_RUNTIME_DIR=$PI_ZSH_RUNTIME_DIR"
echo "PI_ZSH_TRANSCRIPT_ENABLED=$PI_ZSH_TRANSCRIPT_ENABLED"
echo "PI_ZSH_TRANSCRIPT_DIR=$PI_ZSH_TRANSCRIPT_DIR"
echo "Try: ## list all files"
EOF

exec env ZDOTDIR="$tmpdir" zsh -i
