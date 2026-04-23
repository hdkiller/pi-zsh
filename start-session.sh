#!/usr/bin/env bash
set -euo pipefail

# Prints the recommended bootstrap info for a new pi-zsh session.
# Usage:
#   ./start-session.sh
#
# Intended to make starting a fresh coding session fast and obvious.

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

cat <<EOF
pi-zsh session bootstrap
========================

Workdir:
  $script_dir

Read first:
  - AGENT.md
  - README.md
  - SESSION_START.md
  - SESSION_PROMPT.md
  - pi-zsh.plugin.zsh
  - bin/pi-zsh-agent

Suggested next action:
  Start an agent session with:

    pi "$(tr '\n' ' ' < "$script_dir/SESSION_PROMPT.md" | sed 's/  */ /g')"

Or, simply point the agent at this folder and ask it to follow SESSION_PROMPT.md.
EOF
