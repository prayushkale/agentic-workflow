#!/usr/bin/env bash
# Cross-platform Notification & Audio Summary Hook (macOS local + Linux VM)
# Triggers on Claude Code Stop and Notification events.
#
# Optional env vars:
#   WORKFLOW_AUDIO=0             -> Disable macOS spoken audio summary (default: 1 on local Mac)
#   WORKFLOW_AUDIO_VOICE=Samantha -> macOS voice name (default: system default)
#   WORKFLOW_AUDIO_RATE=195      -> Speech rate in words per minute
#   WORKFLOW_NTFY_TOPIC=my-topic -> Push notification topic on https://ntfy.sh (great for VMs!)
#   WORKFLOW_WEBHOOK_URL=https://... -> Optional Discord/Slack/custom JSON webhook for VMs

set -euo pipefail

EVENT_TYPE="${1:-stop}"
PROJECT_ROOT="${CLAUDE_PROJECT_DIR:-}"
if [[ -z "$PROJECT_ROOT" ]]; then
  PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
fi

PAYLOAD="$(cat || true)"

SUMMARY="$(python3 - "$PROJECT_ROOT" "$EVENT_TYPE" "$PAYLOAD" <<'PYEOF'
import json
import os
import re
import sys

project_root, event_type, raw_payload = sys.argv[1], sys.argv[2], sys.argv[3]
project_name = os.path.basename(project_root) or "project"
stage = ""

state_path = os.path.join(project_root, ".workflow", "state.json")
if os.path.exists(state_path):
    try:
        with open(state_path, "r", encoding="utf-8") as f:
            st = json.load(f)
            stage = st.get("current_stage", "")
            if st.get("project_name"):
                project_name = st["project_name"]
    except Exception:
        pass

text = ""
try:
    data = json.loads(raw_payload) if raw_payload.strip() else {}
    text = (
        data.get("message")
        or data.get("last_assistant_message")
        or data.get("summary")
        or ""
    )
except Exception:
    pass

# Clean markdown/code into crisp spoken text
text = re.sub(r"\x60\x60\x60.*?\x60\x60\x60", " ", text, flags=re.DOTALL)
text = re.sub(r"[\x60*_#>|\[\]()]", " ", text)
text = re.sub(r"\s+", " ", text).strip()

if not text:
    if event_type == "attention":
        text = f"Claude needs your input on {project_name}, stage {stage}."
    else:
        text = f"Claude finished a step on {project_name}, stage {stage}."
else:
    # Keep first 1-2 sentences, max ~150 chars for clean speech
    sentences = re.split(r"(?<=[.!?])\s+", text)
    short = " ".join(sentences[:2])
    if len(short) > 150:
        short = short[:147].rsplit(" ", 1)[0] + "..."
    prefix = f"{project_name}, stage {stage}: " if stage else f"{project_name}: "
    text = prefix + short

print(text)
PYEOF
)"

# Append to local log for auditability
mkdir -p "$PROJECT_ROOT/.workflow"
printf '[%s] [%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$EVENT_TYPE" "$SUMMARY" >> "$PROJECT_ROOT/.workflow/notifications.log" 2>/dev/null || true

OS_NAME="$(uname -s)"
IS_SSH="${SSH_CONNECTION:-}"

if [[ "$OS_NAME" == "Darwin" && -z "$IS_SSH" ]]; then
  # Local macOS: Desktop notification + optional spoken audio summary
  TITLE="Claude Code (${EVENT_TYPE})"
  osascript -e "display notification \"${SUMMARY//\"/\\\"}\" with title \"${TITLE}\"" >/dev/null 2>&1 || true

  if [[ "${WORKFLOW_AUDIO:-1}" != "0" ]]; then
    VOICE_ARGS=()
    if [[ -n "${WORKFLOW_AUDIO_VOICE:-}" ]]; then
      VOICE_ARGS=(-v "$WORKFLOW_AUDIO_VOICE")
    fi
    RATE="${WORKFLOW_AUDIO_RATE:-195}"
    # Run in background so it never slows down Claude Code
    nohup say "${VOICE_ARGS[@]}" -r "$RATE" "$SUMMARY" >/dev/null 2>&1 &
  fi
else
  # Remote Linux VM / SSH: ntfy.sh push notification + optional webhook + terminal bell
  if [[ -n "${WORKFLOW_NTFY_TOPIC:-}" ]]; then
    PRIORITY="default"
    [[ "$EVENT_TYPE" == "attention" ]] && PRIORITY="high"
    nohup curl -fsS -H "Title: Claude Code (${EVENT_TYPE})" -H "Priority: ${PRIORITY}" \
      -d "$SUMMARY" "https://ntfy.sh/${WORKFLOW_NTFY_TOPIC}" >/dev/null 2>&1 &
  fi

  if [[ -n "${WORKFLOW_WEBHOOK_URL:-}" ]]; then
    JSON_BODY="$(python3 -c 'import json,sys; print(json.dumps({"content": sys.argv[1], "text": sys.argv[1]}))' "$SUMMARY")"
    nohup curl -fsS -H "Content-Type: application/json" -d "$JSON_BODY" \
      "$WORKFLOW_WEBHOOK_URL" >/dev/null 2>&1 &
  fi

  printf '\a' >/dev/tty 2>/dev/null || true
fi

exit 0
