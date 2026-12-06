#!/usr/bin/env bash
# Cross-platform notification + sound + spoken summary hook (macOS local + Linux VM).
#
# Usage (from .claude/settings.json):
#   notify.sh permission  -> PermissionRequest: fires IMMEDIATELY when Claude waits for approval (loud)
#   notify.sh attention   -> Notification (elicitation / agent_needs_input): Claude needs your input (loud)
#   notify.sh idle        -> Notification (idle_prompt): Claude has been waiting ~60s (soft reminder)
#   notify.sh stop        -> Stop: Claude finished a step (soft)
#   notify.sh park "<msg>" -> Autopilot parked a story (push only; called by .workflow/scripts)
#
# Optional env vars:
#   WORKFLOW_AUDIO=0                    -> no sounds and no speech
#   WORKFLOW_SPEECH=0                   -> keep chimes, skip the spoken summary
#   WORKFLOW_SOUND_ATTENTION=Sosumi     -> macOS sound for permission/attention (/System/Library/Sounds/*.aiff)
#   WORKFLOW_SOUND_DONE=Glass           -> macOS sound for stop/idle
#   WORKFLOW_SOUND_VOLUME=2             -> afplay volume multiplier (1 = normal)
#   WORKFLOW_AUDIO_VOICE=Samantha       -> macOS voice for the spoken summary
#   WORKFLOW_AUDIO_RATE=195             -> speech rate (words per minute)
#   WORKFLOW_NTFY_TOPIC=my-topic        -> phone push via https://ntfy.sh (VMs, and autopilot parks)
#   WORKFLOW_WEBHOOK_URL=https://...    -> Discord/Slack/custom JSON webhook
#   WORKFLOW_AUTOPILOT=1                -> set by autopilot runs: silent, push only on "park"
#
# NOTE: macOS ships bash 3.2, where "${empty_array[@]}" under `set -u` is an
# "unbound variable" error. That bug silenced the spoken summary in kit v1.
# This script therefore avoids `set -u` array expansions entirely.

set -eo pipefail

EVENT_TYPE="${1:-stop}"
EXTRA_MSG="${2:-}"
PROJECT_ROOT="${CLAUDE_PROJECT_DIR:-}"
if [[ -z "$PROJECT_ROOT" ]]; then
  PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
fi

PAYLOAD=""
if [[ "$EVENT_TYPE" != "park" ]]; then
  PAYLOAD="$(cat 2>/dev/null || true)"
fi

SUMMARY="$(python3 - "$PROJECT_ROOT" "$EVENT_TYPE" "$PAYLOAD" "$EXTRA_MSG" <<'PYEOF'
import json, os, re, subprocess, sys

project_root, event_type, raw_payload, extra = sys.argv[1:5]
project_name = os.path.basename(project_root) or "project"
stage = ""
try:
    with open(os.path.join(project_root, ".workflow", "state.json"), encoding="utf-8") as f:
        st = json.load(f)
    stage = st.get("current_stage", "")
    project_name = st.get("project_name") or project_name
except Exception:
    pass

# Story Sessions run on feat/<ticket>-slug branches: prefix the ticket so parallel panes are distinguishable.
ticket = ""
try:
    branch = subprocess.check_output(["git", "-C", project_root, "rev-parse", "--abbrev-ref", "HEAD"],
                                     stderr=subprocess.DEVNULL, text=True).strip()
    m = re.match(r"^(?:feat|fix|chore)/([A-Za-z]+-\d+)", branch)
    if m:
        ticket = m.group(1).upper()
except Exception:
    pass

data = {}
try:
    data = json.loads(raw_payload) if raw_payload.strip() else {}
except Exception:
    pass

if event_type == "permission":
    tool = data.get("tool_name") or "a tool"
    text = f"needs your permission to run {tool}."
elif event_type == "park":
    text = extra or "a story was parked and needs you."
else:
    text = data.get("message") or data.get("last_assistant_message") or ""
    text = re.sub(r"\x60\x60\x60.*?\x60\x60\x60", " ", text, flags=re.DOTALL)
    text = re.sub(r"[\x60*_#>|\[\]()]", " ", text)
    text = re.sub(r"\s+", " ", text).strip()
    if text:
        short = " ".join(re.split(r"(?<=[.!?])\s+", text)[:2])
        if len(short) > 150:
            short = short[:147].rsplit(" ", 1)[0] + "..."
        text = short
    elif event_type in ("attention", "idle"):
        text = "needs your input."
    else:
        text = "finished a step."

who = ticket or project_name
where = f", stage {stage}" if stage and not ticket else ""
print(f"{who}{where}: {text}")
PYEOF
)"

mkdir -p "$PROJECT_ROOT/.workflow"
printf '[%s] [%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$EVENT_TYPE" "$SUMMARY" \
  >> "$PROJECT_ROOT/.workflow/notifications.log" 2>/dev/null || true

push_remote() {
  local priority="$1"
  if [[ -n "${WORKFLOW_NTFY_TOPIC:-}" ]]; then
    nohup curl -fsS -H "Title: Claude Code (${EVENT_TYPE})" -H "Priority: ${priority}" \
      -d "$SUMMARY" "https://ntfy.sh/${WORKFLOW_NTFY_TOPIC}" >/dev/null 2>&1 &
  fi
  if [[ -n "${WORKFLOW_WEBHOOK_URL:-}" ]]; then
    local body
    body="$(python3 -c 'import json,sys; print(json.dumps({"content": sys.argv[1], "text": sys.argv[1]}))' "$SUMMARY")"
    nohup curl -fsS -H "Content-Type: application/json" -d "$body" "$WORKFLOW_WEBHOOK_URL" >/dev/null 2>&1 &
  fi
}

# Autopilot: stay silent overnight; only parked stories push to the phone.
if [[ "${WORKFLOW_AUTOPILOT:-0}" == "1" || "$EVENT_TYPE" == "park" ]]; then
  [[ "$EVENT_TYPE" == "park" ]] && push_remote high
  exit 0
fi

case "$EVENT_TYPE" in
  permission|attention) LOUD=1 ;;
  *) LOUD=0 ;;
esac

if [[ "$(uname -s)" == "Darwin" && -z "${SSH_CONNECTION:-}" ]]; then
  # Banner (silently fails unless Script Editor may post notifications; see .workflow/guides/macos-notifications.md)
  osascript -e "display notification \"${SUMMARY//\"/\\\"}\" with title \"Claude Code (${EVENT_TYPE})\"" >/dev/null 2>&1 || true

  if [[ "${WORKFLOW_AUDIO:-1}" != "0" ]]; then
    if [[ "$LOUD" == "1" ]]; then
      SOUND="${WORKFLOW_SOUND_ATTENTION:-Sosumi}"
    else
      SOUND="${WORKFLOW_SOUND_DONE:-Glass}"
    fi
    VOLUME="${WORKFLOW_SOUND_VOLUME:-2}"
    RATE="${WORKFLOW_AUDIO_RATE:-195}"
    VOICE="${WORKFLOW_AUDIO_VOICE:-}"
    SPEAK="${WORKFLOW_SPEECH:-1}"
    # Chime first (twice when loud), then speech; detached so Claude Code never waits on audio.
    nohup bash -c '
      snd="/System/Library/Sounds/$1.aiff"
      [[ -f "$snd" ]] || snd="/System/Library/Sounds/Glass.aiff"
      afplay -v "$2" "$snd" 2>/dev/null
      [[ "$3" == "1" ]] && afplay -v "$2" "$snd" 2>/dev/null
      if [[ "$4" != "0" ]]; then
        if [[ -n "$6" ]]; then say -v "$6" -r "$5" "$7"; else say -r "$5" "$7"; fi
      fi
    ' _ "$SOUND" "$VOLUME" "$LOUD" "$SPEAK" "$RATE" "$VOICE" "$SUMMARY" >/dev/null 2>&1 &
  fi
else
  # Remote Linux VM / SSH: push + terminal bell
  if [[ "$LOUD" == "1" ]]; then push_remote high; else push_remote default; fi
  printf '\a' >/dev/tty 2>/dev/null || true
fi

exit 0
