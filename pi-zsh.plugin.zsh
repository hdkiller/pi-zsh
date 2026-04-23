# pi-zsh.plugin.zsh
#
# Minimal zsh integration sketch for pi agent mode.
# Load with:
#   source /path/to/pi-zsh.plugin.zsh

setopt localoptions no_aliases

: ${PI_ZSH_HISTORY_LIMIT:=20}
: ${PI_ZSH_DRY_RUN:=0}
: ${PI_ZSH_DEBUG:=0}
: ${PI_ZSH_AGENT_HELPER:=}
: ${PI_ZSH_SESSION_ID:=pi-zsh-$$}

_pi_zsh_collect_history() {
  emulate -L zsh
  local limit=${1:-$PI_ZSH_HISTORY_LIMIT}
  fc -ln -$limit -1 2>/dev/null | sed '/^[[:space:]]*$/d'
}

_pi_zsh_helper_path() {
  emulate -L zsh
  if [[ -n "$PI_ZSH_AGENT_HELPER" ]]; then
    print -r -- "$PI_ZSH_AGENT_HELPER"
    return 0
  fi
  if [[ -n "$PI_ZSH_PLUGIN_PATH" ]]; then
    print -r -- "${PI_ZSH_PLUGIN_PATH:h}/bin/pi-zsh-agent"
    return 0
  fi
  print -r -- "bin/pi-zsh-agent"
}

_pi_zsh_make_request_json() {
  emulate -L zsh
  local prompt="$1"
  local cwd="$PWD"
  local session_id="$PI_ZSH_SESSION_ID"
  local helper
  helper=$(_pi_zsh_helper_path)
  local history
  history=$(_pi_zsh_collect_history)

  PROMPT_VALUE="$prompt" CWD_VALUE="$cwd" SESSION_ID_VALUE="$session_id" HISTORY_VALUE="$history" python3 - <<'PY'
import json, os
history = [line for line in os.environ.get("HISTORY_VALUE", "").splitlines() if line.strip()]
print(json.dumps({
    "version": 1,
    "mode": "shell-agent",
    "session_id": os.environ.get("SESSION_ID_VALUE", "unknown"),
    "cwd": os.environ.get("CWD_VALUE", "."),
    "prompt": os.environ.get("PROMPT_VALUE", ""),
    "history": history,
}))
PY
}

_pi_zsh_response_field() {
  emulate -L zsh
  local response_json="$1"
  local field="$2"
  RESPONSE_JSON="$response_json" RESPONSE_FIELD="$field" python3 - <<'PY'
import json, os
try:
    data = json.loads(os.environ["RESPONSE_JSON"])
except Exception:
    raise SystemExit(1)
value = data.get(os.environ["RESPONSE_FIELD"], "")
if isinstance(value, bool):
    print("true" if value else "false")
elif isinstance(value, str):
    print(value)
elif value is not None:
    print(value)
PY
}

_pi_zsh_render_response() {
  emulate -L zsh
  local response_json="$1"

  RESPONSE_JSON="$response_json" python3 - <<'PY'
import json, os, sys
try:
    data = json.loads(os.environ["RESPONSE_JSON"])
except Exception as e:
    print(f"[pi-zsh] invalid response json: {e}", file=sys.stderr)
    raise SystemExit(1)

if not data.get("ok"):
    print(f"[pi-zsh] error: {data.get('error', 'unknown error')}", file=sys.stderr)
    raise SystemExit(0)

action = data.get("action", "suggest")
source = data.get("source", "unknown")
if action == "suggest":
    print(f"[pi-zsh:{source}] {data.get('command', '')}", file=sys.stderr)
    explanation = data.get("explanation", "")
    if explanation:
        print(f"[pi-zsh] {explanation}", file=sys.stderr)
elif action == "ask":
    print(f"[pi-zsh:{source}] question: {data.get('question', '')}", file=sys.stderr)
else:
    print(f"[pi-zsh:{source}] no action", file=sys.stderr)
PY
}

_pi_zsh_interact_with_response() {
  emulate -L zsh
  local response_json="$1"
  local ok
  ok=$(_pi_zsh_response_field "$response_json" "ok" 2>/dev/null || true)
  local action
  action=$(_pi_zsh_response_field "$response_json" "action" 2>/dev/null || true)

  [[ "$ok" == "true" ]] || return 0
  [[ "$action" == "suggest" ]] || return 0

  local command
  command=$(_pi_zsh_response_field "$response_json" "command")
  [[ -n "$command" ]] || return 0

  BUFFER=""
  CURSOR=0
  zle -I
  zle reset-prompt

  local reply oldstty
  oldstty=$(stty -g < /dev/tty 2>/dev/null || true)
  stty -echo < /dev/tty 2>/dev/null || true
  print -u2 -n -- "[pi-zsh] accept? [y]es [e]dit [n]o: "
  read -rk 1 reply < /dev/tty
  [[ -n "$oldstty" ]] && stty "$oldstty" < /dev/tty 2>/dev/null || true
  print -u2 -- "$reply"

  case "$reply" in
    y|Y)
      BUFFER="$command"
      CURSOR=${#BUFFER}
      zle .accept-line
      ;;
    e|E)
      BUFFER="$command"
      CURSOR=${#BUFFER}
      ;;
    *)
      BUFFER=""
      CURSOR=0
      ;;
  esac
}

_pi_zsh_launch_agent() {
  emulate -L zsh
  local prompt="$1"
  local helper
  helper=$(_pi_zsh_helper_path)

  if ! command -v python3 >/dev/null 2>&1; then
    print -u2 -- "[pi-zsh] python3 is required"
    return 1
  fi

  if [[ ! -x "$helper" ]]; then
    print -u2 -- "[pi-zsh] helper not executable: $helper"
    return 1
  fi

  local request_json
  request_json=$(_pi_zsh_make_request_json "$prompt")

  if [[ $PI_ZSH_DEBUG == 1 ]]; then
    print -u2 -- "[pi-zsh] helper=$helper"
    print -u2 -- "[pi-zsh] request=$request_json"
  fi

  if [[ $PI_ZSH_DRY_RUN == 1 ]]; then
    print -u2 -- "[pi-zsh] dry-run request:"
    print -u2 -- "$request_json"
    return 0
  fi

  local response_json
  response_json=$(print -r -- "$request_json" | "$helper") || {
    print -u2 -- "[pi-zsh] helper execution failed"
    return 1
  }

  if [[ $PI_ZSH_DEBUG == 1 ]]; then
    print -u2 -- "[pi-zsh] response=$response_json"
  fi

  print -u2 -- ""
  _pi_zsh_render_response "$response_json"
  _pi_zsh_interact_with_response "$response_json"
}

_pi_zsh_accept_line() {
  emulate -L zsh
  local line="$BUFFER"
  if [[ $line == '## '* ]]; then
    local prompt="${line#\#\# }"
    BUFFER=""
    CURSOR=0
    zle -I
    print -u2 -- ""
    _pi_zsh_launch_agent "$prompt"
    zle reset-prompt
    return 0
  fi
  zle .accept-line
}

zle -N accept-line _pi_zsh_accept_line
