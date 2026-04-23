# pi-zsh.plugin.zsh
#
# Minimal zsh integration sketch for pi agent mode.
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

_pi_zsh_print_agent_line() {
  emulate -L zsh
  local label="$1"
  local text="$2"
  case "$label" in
    prompt)
      _pi_zsh_color "2"
      print -nu2 -- "## "
      _pi_zsh_reset
      print -u2 -- "$text"
      ;;
    why)
      _pi_zsh_color "2"
      print -nu2 -- "   "
      _pi_zsh_reset
      print -u2 -- "$text"
      ;;
    next)
      _pi_zsh_color "2"
      print -nu2 -- "   "
      _pi_zsh_reset
      print -u2 -- "$text"
      ;;
    ask)
      _pi_zsh_color "2"
      print -nu2 -- "## "
      _pi_zsh_reset
      print -u2 -- "$text"
      ;;
    error)
      _pi_zsh_color "31;1"
      print -nu2 -- "## "
      _pi_zsh_reset
      print -u2 -- "$text"
      ;;
    status)
      _pi_zsh_color "2"
      print -nu2 -- "## "
      _pi_zsh_reset
      print -u2 -- "$text"
      ;;
  esac
}

_pi_zsh_clear_current_line() {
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
    _pi_zsh_clear_current_line
    if (( i < lines - 1 )); then
      print -nu2 -- $'\033[1A'
    fi
  done
  print -nu2 -- $'\r'
}

_pi_zsh_start_thinking_indicator() {
  emulate -L zsh
  [[ -t 2 ]] || return 0
  _pi_zsh_clear_current_line
  print -u2 -- ""
  _pi_zsh_clear_current_line
  _pi_zsh_color "2"
  print -nu2 -- "## "
  _pi_zsh_reset
  print -nu2 -- "thinking..."
}

_pi_zsh_stop_thinking_indicator() {
  emulate -L zsh
  [[ -t 2 ]] || return 0
  _pi_zsh_clear_current_line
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

_pi_zsh_append_event() {
  emulate -L zsh
  local event_type="$1"
  local command_text="${2:-}"
  local exit_code="${3:-}"
  [[ "$PI_ZSH_TRANSCRIPT_ENABLED" == "1" ]] || return 0
  local dir
  dir=$(_pi_zsh_ensure_transcript_dir)
  EVENT_TYPE_VALUE="$event_type" COMMAND_VALUE="$command_text" EXIT_CODE_VALUE="$exit_code" SESSION_ID_VALUE="$PI_ZSH_SESSION_ID" CWD_VALUE="$PWD" python3 - <<'PY' >> "$dir/session.jsonl"
import json, os, datetime
payload = {
    "ts": datetime.datetime.utcnow().isoformat() + "Z",
    "type": os.environ.get("EVENT_TYPE_VALUE", "event"),
    "session_id": os.environ.get("SESSION_ID_VALUE", "unknown"),
    "cwd": os.environ.get("CWD_VALUE", "."),
}
cmd = os.environ.get("COMMAND_VALUE", "")
if cmd:
    payload["command"] = cmd
exit_code = os.environ.get("EXIT_CODE_VALUE", "")
if exit_code:
    try:
        payload["exit_code"] = int(exit_code)
    except Exception:
        payload["exit_code"] = exit_code
print(json.dumps(payload))
PY
}

_pi_zsh_collect_transcript_blocks() {
  emulate -L zsh
  [[ "$PI_ZSH_TRANSCRIPT_ENABLED" == "1" ]] || return 0
  local dir
  dir=$(_pi_zsh_transcript_dir)
  local session_file="$dir/session.jsonl"
  local raw_file="$dir/raw.log"
  [[ -f "$session_file" && -f "$raw_file" ]] || return 0
  SESSION_FILE_VALUE="$session_file" RAW_FILE_VALUE="$raw_file" BLOCK_LIMIT_VALUE="$PI_ZSH_OUTPUT_BLOCK_LIMIT" CHAR_LIMIT_VALUE="$PI_ZSH_OUTPUT_CHAR_LIMIT" python3 - <<'PY'
import json, os
session_file = os.environ["SESSION_FILE_VALUE"]
raw_file = os.environ["RAW_FILE_VALUE"]
block_limit = int(os.environ.get("BLOCK_LIMIT_VALUE", "3"))
char_limit = int(os.environ.get("CHAR_LIMIT_VALUE", "4000"))
markers = []
with open(session_file, "r", encoding="utf-8", errors="replace") as f:
    for line in f:
        line=line.strip()
        if not line:
            continue
        try:
            evt = json.loads(line)
        except Exception:
            continue
        if evt.get("type") in {"command_start", "command_end"}:
            markers.append(evt)
markers = markers[-(block_limit * 2 + 4):]
raw = ""
try:
    with open(raw_file, "r", encoding="utf-8", errors="replace") as f:
        raw = f.read()
except FileNotFoundError:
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
    if start_idx == -1:
        start_idx = 0
    else:
        start_idx += 1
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
print(json.dumps(blocks))
PY
}

_pi_zsh_make_request_json() {
  emulate -L zsh
  local prompt="$1"
  local cwd="$PWD"
  local session_id="$PI_ZSH_SESSION_ID"
  local history
  history=$(_pi_zsh_collect_history)
  local transcript_blocks
  transcript_blocks=$(_pi_zsh_collect_transcript_blocks)

  PROMPT_VALUE="$prompt" CWD_VALUE="$cwd" SESSION_ID_VALUE="$session_id" HISTORY_VALUE="$history" TRANSCRIPT_BLOCKS_VALUE="$transcript_blocks" python3 - <<'PY'
import json, os
history = [line for line in os.environ.get("HISTORY_VALUE", "").splitlines() if line.strip()]
blocks_raw = os.environ.get("TRANSCRIPT_BLOCKS_VALUE", "")
try:
    transcript_blocks = json.loads(blocks_raw) if blocks_raw else []
except Exception:
    transcript_blocks = []
print(json.dumps({
    "version": 1,
    "mode": "shell-agent",
    "session_id": os.environ.get("SESSION_ID_VALUE", "unknown"),
    "cwd": os.environ.get("CWD_VALUE", "."),
    "prompt": os.environ.get("PROMPT_VALUE", ""),
    "history": history,
    "transcript_blocks": transcript_blocks,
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
  local ok action command explanation question error_text
  ok=$(_pi_zsh_response_field "$response_json" "ok" 2>/dev/null || true)
  action=$(_pi_zsh_response_field "$response_json" "action" 2>/dev/null || true)
  command=$(_pi_zsh_response_field "$response_json" "command" 2>/dev/null || true)
  explanation=$(_pi_zsh_response_field "$response_json" "explanation" 2>/dev/null || true)
  question=$(_pi_zsh_response_field "$response_json" "question" 2>/dev/null || true)
  error_text=$(_pi_zsh_response_field "$response_json" "error" 2>/dev/null || true)

  if [[ "$ok" != "true" ]]; then
    _pi_zsh_print_agent_line error "${error_text:-unknown error}"
    return 0
  fi

  case "$action" in
    suggest)
      _pi_zsh_print_agent_line prompt "$command"
      typeset -g PI_ZSH_LAST_RENDER_LINES=1
      if [[ -n "$explanation" ]]; then
        print -u2 -- ""
        _pi_zsh_print_agent_line why "$explanation"
        (( PI_ZSH_LAST_RENDER_LINES += 2 ))
      fi
      ;;
    ask)
      _pi_zsh_print_agent_line ask "$question"
      typeset -g PI_ZSH_LAST_RENDER_LINES=1
      if [[ -n "$explanation" ]]; then
        print -u2 -- ""
        _pi_zsh_print_agent_line why "$explanation"
        (( PI_ZSH_LAST_RENDER_LINES += 2 ))
      fi
      ;;
    *)
      _pi_zsh_print_agent_line status "no action"
      typeset -g PI_ZSH_LAST_RENDER_LINES=1
      ;;
  esac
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

  local reply
  _pi_zsh_clear_current_line
  print -u2 -- ""
  _pi_zsh_print_agent_line next "[y] run  [e] edit  [n] cancel"
  (( PI_ZSH_LAST_RENDER_LINES += 2 ))
  read -rk 1 reply < /dev/tty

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
    n|N|$'\n'|'')
      BUFFER=""
      CURSOR=0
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
  typeset -g PI_ZSH_LAST_START_MARKER="$marker"
  print -r -- "$marker" >> "$(_pi_zsh_transcript_dir)/raw.log"
  MARKER_VALUE="$marker" COMMAND_ID_VALUE="$PI_ZSH_LAST_COMMAND_ID" COMMAND_VALUE="$command_text" SESSION_ID_VALUE="$PI_ZSH_SESSION_ID" CWD_VALUE="$PWD" python3 - <<'PY' >> "$(_pi_zsh_transcript_dir)/session.jsonl"
import json, os, datetime
print(json.dumps({
    "ts": datetime.datetime.utcnow().isoformat() + "Z",
    "type": "command_start",
    "session_id": os.environ.get("SESSION_ID_VALUE", "unknown"),
    "command_id": os.environ.get("COMMAND_ID_VALUE", "unknown"),
    "command": os.environ.get("COMMAND_VALUE", ""),
    "cwd": os.environ.get("CWD_VALUE", "."),
    "marker": os.environ.get("MARKER_VALUE", "")
}))
PY
}

_pi_zsh_precmd() {
  emulate -L zsh
  [[ "$PI_ZSH_TRANSCRIPT_ENABLED" == "1" ]] || return 0
  local exit_code="$?"
  [[ -n "${PI_ZSH_LAST_COMMAND_ID:-}" ]] || return 0
  local marker="__PI_ZSH_CMD_END__:${PI_ZSH_LAST_COMMAND_ID}__"
  print -r -- "$marker" >> "$(_pi_zsh_transcript_dir)/raw.log"
  MARKER_VALUE="$marker" COMMAND_ID_VALUE="$PI_ZSH_LAST_COMMAND_ID" EXIT_CODE_VALUE="$exit_code" SESSION_ID_VALUE="$PI_ZSH_SESSION_ID" CWD_VALUE="$PWD" python3 - <<'PY' >> "$(_pi_zsh_transcript_dir)/session.jsonl"
import json, os, datetime
payload = {
    "ts": datetime.datetime.utcnow().isoformat() + "Z",
    "type": "command_end",
    "session_id": os.environ.get("SESSION_ID_VALUE", "unknown"),
    "command_id": os.environ.get("COMMAND_ID_VALUE", "unknown"),
    "cwd": os.environ.get("CWD_VALUE", "."),
    "marker": os.environ.get("MARKER_VALUE", ""),
}
try:
    payload["exit_code"] = int(os.environ.get("EXIT_CODE_VALUE", "0"))
except Exception:
    payload["exit_code"] = os.environ.get("EXIT_CODE_VALUE", "0")
print(json.dumps(payload))
PY
  unset PI_ZSH_LAST_COMMAND_ID PI_ZSH_LAST_START_MARKER
}

_pi_zsh_enable_transcript_logging() {
  emulate -L zsh
  [[ "$PI_ZSH_TRANSCRIPT_ENABLED" == "1" ]] || return 0
  local dir
  dir=$(_pi_zsh_ensure_transcript_dir)
  : >| "$dir/session.jsonl"
  : >| "$dir/raw.log"
  exec 3>&1 4>&2
  exec > >(tee -a "$dir/raw.log" >&3) 2> >(tee -a "$dir/raw.log" >&4)
  autoload -Uz add-zsh-hook
  add-zsh-hook preexec _pi_zsh_preexec
  add-zsh-hook precmd _pi_zsh_precmd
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
  _pi_zsh_start_thinking_indicator
  response_json=$(print -r -- "$request_json" | "$helper") || {
    _pi_zsh_stop_thinking_indicator
    _pi_zsh_print_agent_line error "helper execution failed"
    return 1
  }
  _pi_zsh_stop_thinking_indicator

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
    zle -R
    _pi_zsh_clear_current_line
    _pi_zsh_launch_agent "$prompt"
    zle reset-prompt
    return 0
  fi
  zle .accept-line
}

zle -N accept-line _pi_zsh_accept_line

_pi_zsh_enable_transcript_logging
