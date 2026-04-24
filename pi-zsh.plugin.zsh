# pi-zsh.plugin.zsh
#
# Stable zsh integration for pi agent mode.
# Load with:
#   source /path/to/pi-zsh.plugin.zsh

setopt localoptions no_aliases

: ${PI_ZSH_HISTORY_LIMIT:=20}
: ${PI_ZSH_OUTPUT_BLOCK_LIMIT:=3}
: ${PI_ZSH_OUTPUT_CHAR_LIMIT:=4000}
: ${PI_ZSH_DRY_RUN:=0}
: ${PI_ZSH_DEBUG:=0}
: ${PI_ZSH_AGENT_HELPER:=}
: ${PI_ZSH_SESSION_ID:=pi-zsh-$$}
: ${PI_ZSH_TRANSCRIPT_DIR:=}
: ${PI_ZSH_TRANSCRIPT_ENABLED:=0}
: ${PI_ZSH_STYLE:=1}
: ${PI_ZSH_CONTROL_MODE:=pi-rpc}

_pi_zsh_color() {
  emulate -L zsh
  local code="$1"
  if [[ "$PI_ZSH_STYLE" == "1" ]] && [[ -t 2 ]]; then
    print -nr -- $'\033['"$code"'m'
  fi
}

_pi_zsh_reset() {
  emulate -L zsh
  if [[ "$PI_ZSH_STYLE" == "1" ]] && [[ -t 2 ]]; then
    print -nr -- $'\033[0m'
  fi
}

_pi_zsh_print_hash_prefix() {
  emulate -L zsh
  _pi_zsh_color "2"
  print -nu2 -- "## "
  _pi_zsh_reset
}

_pi_zsh_print_agent_command() {
  emulate -L zsh
  _pi_zsh_print_hash_prefix
  print -u2 -- "$1"
}

_pi_zsh_print_agent_subtle() {
  emulate -L zsh
  _pi_zsh_color "2"
  print -nu2 -- "   "
  _pi_zsh_reset
  print -u2 -- "$1"
}

_pi_zsh_print_agent_error() {
  emulate -L zsh
  _pi_zsh_color "31;1"
  print -nu2 -- "## "
  _pi_zsh_reset
  print -u2 -- "$1"
}

_pi_zsh_status_line() {
  emulate -L zsh
  [[ -t 2 ]] || return 0
  print -nu2 -- $'\r\033[2K'
  _pi_zsh_color "2"
  print -nu2 -- "## "
  _pi_zsh_reset
  print -nu2 -- "$1"
}

_pi_zsh_status_clear() {
  emulate -L zsh
  [[ -t 2 ]] || return 0
  print -nu2 -- $'\r\033[2K\r'
}

_pi_zsh_clear_rendered_block() {
  emulate -L zsh
  local lines="${1:-0}"
  [[ -t 2 ]] || return 0
  (( lines > 0 )) || return 0
  local i
  for (( i=0; i<lines; i++ )); do
    print -nu2 -- $'\r\033[2K'
    if (( i < lines - 1 )); then
      print -nu2 -- $'\033[1A'
    fi
  done
  print -nu2 -- $'\r'
}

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

_pi_zsh_transcript_dir() {
  emulate -L zsh
  if [[ -n "$PI_ZSH_TRANSCRIPT_DIR" ]]; then
    print -r -- "$PI_ZSH_TRANSCRIPT_DIR"
  elif [[ -n "$PI_ZSH_PLUGIN_PATH" ]]; then
    print -r -- "${PI_ZSH_PLUGIN_PATH:h}/.pi-zsh"
  else
    print -r -- "$PWD/.pi-zsh"
  fi
}

_pi_zsh_ensure_transcript_dir() {
  emulate -L zsh
  local dir
  dir=$(_pi_zsh_transcript_dir)
  mkdir -p "$dir"
  print -r -- "$dir"
}

_pi_zsh_json_escape() {
  local s="$1"
  s="${s//\\/\\\\}"
  s="${s//\"/\\\"}"
  s="${s//$'\n'/\\n}"
  s="${s//$'\r'/\\r}"
  s="${s//$'\t'/\\t}"
  print -nr -- "$s"
}

_pi_zsh_make_request_json() {
  emulate -L zsh
  local prompt="$1"
  local history=$(_pi_zsh_collect_history)
  local dir=$(_pi_zsh_transcript_dir)
  local session_file="$dir/session_${PI_ZSH_SESSION_ID}.jsonl"
  local raw_file="$dir/raw_${PI_ZSH_SESSION_ID}.log"

  PROMPT_VALUE="$prompt" \
  CWD_VALUE="$PWD" \
  SESSION_ID_VALUE="$PI_ZSH_SESSION_ID" \
  HISTORY_VALUE="$history" \
  SESSION_FILE_VALUE="$session_file" \
  RAW_FILE_VALUE="$raw_file" \
  BLOCK_LIMIT_VALUE="$PI_ZSH_OUTPUT_BLOCK_LIMIT" \
  CHAR_LIMIT_VALUE="$PI_ZSH_OUTPUT_CHAR_LIMIT" \
  python3 - <<'PY'
import json, os

def get_blocks():
    session_file = os.environ.get("SESSION_FILE_VALUE")
    raw_file = os.environ.get("RAW_FILE_VALUE")
    if not session_file or not raw_file or not os.path.exists(session_file) or not os.path.exists(raw_file):
        return []
    block_limit = int(os.environ.get("BLOCK_LIMIT_VALUE", "3"))
    char_limit = int(os.environ.get("CHAR_LIMIT_VALUE", "4000"))
    markers = []
    with open(session_file, "r", encoding="utf-8", errors="replace") as f:
        for line in f:
            try:
                evt = json.loads(line)
                if evt.get("type") in {"command_start", "command_end"}:
                    markers.append(evt)
            except Exception:
                continue
    markers = markers[-(block_limit * 2 + 4):]
    try:
        with open(raw_file, "rb") as f:
            f.seek(0, 2)
            size = f.tell()
            f.seek(max(0, size - 100000), 0)
            raw = f.read().decode("utf-8", errors="replace")
    except Exception:
        raw = ""
    blocks = []
    starts = [m for m in markers if m.get("type") == "command_start"]
    ends = [m for m in markers if m.get("type") == "command_end"]
    for start in starts[-block_limit:]:
        token = start.get("marker")
        if not token:
            continue
        start_idx = raw.find(token)
        if start_idx == -1:
            continue
        start_idx = raw.find("\n", start_idx)
        start_idx = start_idx + 1 if start_idx != -1 else 0
        end_idx = len(raw)
        for end in ends:
            if end.get("command_id") == start.get("command_id") and end.get("marker"):
                found = raw.find(end["marker"], start_idx)
                if found != -1:
                    end_idx = found
                    break
        output = raw[start_idx:end_idx].strip()
        if len(output) > char_limit:
            output = output[-char_limit:]
        blocks.append({
            "command": start.get("command", ""),
            "cwd": start.get("cwd", "."),
            "output": output,
        })
    return blocks

history = [line for line in os.environ.get("HISTORY_VALUE", "").splitlines() if line.strip()]
print(json.dumps({
    "version": 1,
    "mode": "shell-agent",
    "session_id": os.environ.get("SESSION_ID_VALUE", "unknown"),
    "cwd": os.environ.get("CWD_VALUE", "."),
    "prompt": os.environ.get("PROMPT_VALUE", ""),
    "history": history,
    "transcript_blocks": get_blocks(),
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

_pi_zsh_runtime_dir() {
  emulate -L zsh
  print -r -- "${PI_ZSH_RUNTIME_DIR:-${TMPDIR:-/tmp}/pi-zsh-runtime}"
}

_pi_zsh_socket_path() {
  emulate -L zsh
  local runtime_dir
  runtime_dir=$(_pi_zsh_runtime_dir)
  print -r -- "$runtime_dir/${PI_ZSH_SESSION_ID}.sock"
}

_pi_zsh_manager_request_json() {
  emulate -L zsh
  local manager_action="$1"
  MANAGER_ACTION_VALUE="$manager_action" \
  CWD_VALUE="$PWD" \
  SESSION_ID_VALUE="$PI_ZSH_SESSION_ID" \
  python3 - <<'PY'
import json, os
print(json.dumps({
    "version": 1,
    "manager_action": os.environ.get("MANAGER_ACTION_VALUE", "status"),
    "session_id": os.environ.get("SESSION_ID_VALUE", "unknown"),
    "cwd": os.environ.get("CWD_VALUE", "."),
}))
PY
}

_pi_zsh_control_request() {
  emulate -L zsh
  local manager_action="$1"
  local helper
  helper=$(_pi_zsh_helper_path)

  if [[ ! -x "$helper" ]]; then
    print -r -- '{"ok":false,"error":"helper not executable"}'
    return 1
  fi

  local request_json
  request_json=$(_pi_zsh_manager_request_json "$manager_action")
  PI_ZSH_AGENT_MODE="$PI_ZSH_CONTROL_MODE" print -r -- "$request_json" | "$helper"
}

_pi_zsh_clear_transcript_context() {
  emulate -L zsh
  local dir
  dir=$(_pi_zsh_ensure_transcript_dir)
  : >| "$dir/raw_${PI_ZSH_SESSION_ID}.log"
  : >| "$dir/session_${PI_ZSH_SESSION_ID}.jsonl"
}

_pi_zsh_print_control_result() {
  emulate -L zsh
  local message="$1"
  print -u2 -- ""
  _pi_zsh_print_agent_subtle "$message"
  print -u2 -- ""
}

_pi_zsh_handle_control_command() {
  emulate -L zsh
  local control="$1"
  local response_json ok running error_text socket_path
  socket_path=$(_pi_zsh_socket_path)

  case "$control" in
    clear)
      _pi_zsh_clear_transcript_context
      _pi_zsh_print_control_result "cleared transcript context for this shell session"
      return 0
      ;;
    status)
      response_json=$(_pi_zsh_control_request status)
      ok=$(_pi_zsh_response_field "$response_json" "ok" 2>/dev/null || true)
      running=$(_pi_zsh_response_field "$response_json" "running" 2>/dev/null || true)
      error_text=$(_pi_zsh_response_field "$response_json" "error" 2>/dev/null || true)
      if [[ "$ok" != "true" ]]; then
        _pi_zsh_print_agent_error "${error_text:-failed to get rpc status}"
        return 1
      fi
      if [[ "$running" == "true" ]]; then
        _pi_zsh_print_control_result "rpc session running · session=$PI_ZSH_SESSION_ID · socket=$socket_path"
      else
        _pi_zsh_print_control_result "rpc session stopped · session=$PI_ZSH_SESSION_ID"
      fi
      return 0
      ;;
    stop)
      response_json=$(_pi_zsh_control_request stop)
      ok=$(_pi_zsh_response_field "$response_json" "ok" 2>/dev/null || true)
      error_text=$(_pi_zsh_response_field "$response_json" "error" 2>/dev/null || true)
      if [[ "$ok" != "true" ]]; then
        _pi_zsh_print_agent_error "${error_text:-failed to stop rpc session}"
        return 1
      fi
      _pi_zsh_print_control_result "stopped rpc session for this shell"
      return 0
      ;;
    restart)
      response_json=$(_pi_zsh_control_request restart)
      ok=$(_pi_zsh_response_field "$response_json" "ok" 2>/dev/null || true)
      running=$(_pi_zsh_response_field "$response_json" "running" 2>/dev/null || true)
      error_text=$(_pi_zsh_response_field "$response_json" "error" 2>/dev/null || true)
      if [[ "$ok" != "true" || "$running" != "true" ]]; then
        _pi_zsh_print_agent_error "${error_text:-failed to restart rpc session}"
        return 1
      fi
      _pi_zsh_print_control_result "restarted rpc session · session=$PI_ZSH_SESSION_ID"
      return 0
      ;;
    *)
      _pi_zsh_print_agent_error "unknown control command: ##/$control"
      _pi_zsh_print_control_result "available: ##/clear  ##/status  ##/stop  ##/restart"
      return 1
      ;;
  esac
}

_pi_zsh_render_response() {
  emulate -L zsh
  local response_json="$1"
  local ok action command explanation question error_text
  ok=$(_pi_zsh_response_field "$response_json" "ok" 2>/dev/null || true)
  action=$(_pi_zsh_response_field "$response_json" "action" 2>/dev/null || true)
  command=$(_pi_zsh_response_field "$response_json" "command" 2>/dev/null || true)
  explanation=$(_pi_zsh_response_field "$response_json" "explanation" 2>/dev/null || true)
  question=$(_pi_zsh_response_field "$response_json" "question" 2>/dev/null || true)
  error_text=$(_pi_zsh_response_field "$response_json" "error" 2>/dev/null || true)

  typeset -g PI_ZSH_RESPONSE_ACTION=""
  typeset -g PI_ZSH_RESPONSE_COMMAND=""

  if [[ "$ok" != "true" ]]; then
    _pi_zsh_print_agent_error "${error_text:-unknown error}"
    return 1
  fi

  typeset -g PI_ZSH_LAST_RENDER_LINES=1
  case "$action" in
    suggest)
      _pi_zsh_print_agent_command "$command"
      if [[ -n "$explanation" ]]; then
        print -u2 -- ""
        _pi_zsh_print_agent_subtle "$explanation"
        (( PI_ZSH_LAST_RENDER_LINES += 2 ))
      fi
      ;;
    ask)
      _pi_zsh_print_agent_command "$question"
      if [[ -n "$explanation" ]]; then
        print -u2 -- ""
        _pi_zsh_print_agent_subtle "$explanation"
        (( PI_ZSH_LAST_RENDER_LINES += 2 ))
      fi
      ;;
    *)
      _pi_zsh_print_agent_command "no action"
      ;;
  esac

  typeset -g PI_ZSH_RESPONSE_ACTION="$action"
  typeset -g PI_ZSH_RESPONSE_COMMAND="$command"
}

_pi_zsh_interact_with_response() {
  emulate -L zsh
  local action="$1"
  local command="$2"

  [[ "$action" == "suggest" ]] || return 0
  [[ -n "$command" ]] || return 0

  print -u2 -- ""
  _pi_zsh_print_agent_subtle "[y] run  [e] edit  [n] cancel"
  (( PI_ZSH_LAST_RENDER_LINES += 2 ))

  local reply oldstty
  oldstty=$(stty -g < /dev/tty 2>/dev/null || true)
  stty -echo -icanon min 1 time 0 < /dev/tty 2>/dev/null || true
  read -rk 1 reply < /dev/tty
  [[ -n "$oldstty" ]] && stty "$oldstty" < /dev/tty 2>/dev/null || true
  print -u2 -- ""

  _pi_zsh_clear_rendered_block "${PI_ZSH_LAST_RENDER_LINES:-0}"
  unset PI_ZSH_LAST_RENDER_LINES

  case "$reply" in
    y|Y)
      BUFFER="$command"
      CURSOR=${#BUFFER}
      zle .accept-line
      ;;
    e|E)
      BUFFER="$command"
      CURSOR=${#BUFFER}
      zle reset-prompt
      ;;
    *)
      BUFFER=""
      CURSOR=0
      zle reset-prompt
      ;;
  esac
}

_pi_zsh_preexec() {
  emulate -L zsh
  [[ "$PI_ZSH_TRANSCRIPT_ENABLED" == "1" ]] || return 0
  local command_text="$1"
  typeset -g PI_ZSH_LAST_COMMAND_ID="${EPOCHREALTIME:-$SECONDS}-$$"
  local marker="__PI_ZSH_CMD_START__:${PI_ZSH_LAST_COMMAND_ID}__"
  local dir=$(_pi_zsh_transcript_dir)
  print -r -- "$marker" >> "$dir/raw_${PI_ZSH_SESSION_ID}.log"

  local ts=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
  local json="{\"ts\":\"$ts\",\"type\":\"command_start\",\"session_id\":\"$PI_ZSH_SESSION_ID\",\"command_id\":\"$PI_ZSH_LAST_COMMAND_ID\",\"command\":\"$(_pi_zsh_json_escape "$command_text")\",\"cwd\":\"$(_pi_zsh_json_escape "$PWD")\",\"marker\":\"$marker\"}"
  print -r -- "$json" >> "$dir/session_${PI_ZSH_SESSION_ID}.jsonl"
}

_pi_zsh_precmd() {
  emulate -L zsh
  [[ "$PI_ZSH_TRANSCRIPT_ENABLED" == "1" ]] || return 0
  local exit_code="$?"
  [[ -n "${PI_ZSH_LAST_COMMAND_ID:-}" ]] || return 0
  local marker="__PI_ZSH_CMD_END__:${PI_ZSH_LAST_COMMAND_ID}__"
  local dir=$(_pi_zsh_transcript_dir)
  print -r -- "$marker" >> "$dir/raw_${PI_ZSH_SESSION_ID}.log"

  local ts=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
  local json="{\"ts\":\"$ts\",\"type\":\"command_end\",\"session_id\":\"$PI_ZSH_SESSION_ID\",\"command_id\":\"$PI_ZSH_LAST_COMMAND_ID\",\"cwd\":\"$(_pi_zsh_json_escape "$PWD")\",\"marker\":\"$marker\",\"exit_code\":$exit_code}"
  print -r -- "$json" >> "$dir/session_${PI_ZSH_SESSION_ID}.jsonl"

  unset PI_ZSH_LAST_COMMAND_ID
}

_pi_zsh_enable_transcript_logging() {
  emulate -L zsh
  [[ "$PI_ZSH_TRANSCRIPT_ENABLED" == "1" ]] || return 0
  local dir
  dir=$(_pi_zsh_ensure_transcript_dir)
  local raw_file="$dir/raw_${PI_ZSH_SESSION_ID}.log"
  local session_file="$dir/session_${PI_ZSH_SESSION_ID}.jsonl"

  : >| "$raw_file"
  : >| "$session_file"

  exec 3>&1 4>&2
  exec > >(tee -a "$raw_file" >&3) 2> >(tee -a "$raw_file" >&4)

  autoload -Uz add-zsh-hook
  add-zsh-hook preexec _pi_zsh_preexec
  add-zsh-hook precmd _pi_zsh_precmd
}

_pi_zsh_cleanup() {
  emulate -L zsh
  local runtime_dir="${PI_ZSH_RUNTIME_DIR:-${TMPDIR:-/tmp}/pi-zsh-runtime}"
  local socket_path="$runtime_dir/${PI_ZSH_SESSION_ID}.sock"

  if [[ -S "$socket_path" ]]; then
    local helper
    helper=$(_pi_zsh_helper_path)
    if [[ -x "$helper" ]]; then
      PI_ZSH_AGENT_MODE=pi-rpc print -r '{"manager_action":"stop"}' | "$helper" >/dev/null 2>&1
    fi
  fi
}

_pi_zsh_launch_agent() {
  emulate -L zsh
  local prompt="$1"
  local helper
  helper=$(_pi_zsh_helper_path)

  if ! command -v python3 >/dev/null 2>&1; then
    _pi_zsh_print_agent_error "python3 is required"
    return 1
  fi

  if [[ ! -x "$helper" ]]; then
    _pi_zsh_print_agent_error "helper not executable: $helper"
    return 1
  fi

  _pi_zsh_status_line "gathering context..."
  local request_json
  request_json=$(_pi_zsh_make_request_json "$prompt")

  if [[ $PI_ZSH_DEBUG == 1 ]]; then
    print -u2 -- "[pi-zsh] helper=$helper"
    print -u2 -- "[pi-zsh] request=$request_json"
  fi

  if [[ $PI_ZSH_DRY_RUN == 1 ]]; then
    _pi_zsh_print_agent_subtle "dry-run"
    return 0
  fi

  _pi_zsh_status_line "waiting for pi..."

  local response_json
  response_json=$(print -r -- "$request_json" | "$helper") || {
    _pi_zsh_print_agent_error "helper execution failed"
    return 1
  }

  if [[ $PI_ZSH_DEBUG == 1 ]]; then
    print -u2 -- "[pi-zsh] response=$response_json"
  fi

  _pi_zsh_status_clear
  print -u2 -- ""
  _pi_zsh_render_response "$response_json" || return 1
  _pi_zsh_interact_with_response "$PI_ZSH_RESPONSE_ACTION" "$PI_ZSH_RESPONSE_COMMAND"
}

_pi_zsh_accept_line() {
  emulate -L zsh
  if [[ $BUFFER == '##/'* ]]; then
    local control="${BUFFER#\#\#/}"
    BUFFER=""
    CURSOR=0
    zle -I
    _pi_zsh_handle_control_command "$control"
    zle reset-prompt
    return 0
  fi
  if [[ $BUFFER == '## '* ]]; then
    local prompt="${BUFFER#\#\# }"
    BUFFER=""
    CURSOR=0
    zle -I
    _pi_zsh_launch_agent "$prompt"
    zle reset-prompt
    return 0
  fi
  zle .accept-line
}

zle -N accept-line _pi_zsh_accept_line

autoload -Uz add-zsh-hook
add-zsh-hook zshexit _pi_zsh_cleanup

_pi_zsh_enable_transcript_logging
