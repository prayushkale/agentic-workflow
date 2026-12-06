#!/usr/bin/env bash
# Autopilot LANE: keeps claiming the next ready story and runs it in a FRESH headless Claude session
# (`claude -p "/autopilot-story <TICKET>"`) inside that story's worktree, until the backlog is done,
# the time/story limit is hit, the weekly usage limit runs out, or .workflow/STOP exists.
#
# Started by .workflow/scripts/autopilot-start.sh (one lane per herdr pane). Run it yourself, never via Claude.
# Usage: autopilot.sh <lane-number>
set -uo pipefail

LANE="${1:-1}"
SCRIPTS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MAIN="$(cd "$SCRIPTS/../.." && pwd)"
COMMON="$(git -C "$MAIN" rev-parse --path-format=absolute --git-common-dir)"
LOCKS="$COMMON/workflow-locks"
CFG="$LOCKS/autopilot.json"
LOGDIR="$MAIN/.workflow/autopilot/logs"
MAX_TURNS="${AUTOPILOT_MAX_TURNS:-$(python3 -c 'import json,sys
try: print(json.load(open(sys.argv[1])).get("workflow",{}).get("autopilot_max_turns",300))
except Exception: print(300)' "$MAIN/.workflow/models.json")}"
mkdir -p "$LOGDIR" "$LOCKS/lanes"

# Stay on the subscription (with ANTHROPIC_API_KEY set, -p bills the API), wait out usage-limit resets,
# and tell every hook this is an unattended run (silent notifications, autopilot guards, stop gate).
unset ANTHROPIC_API_KEY
export CLAUDE_CODE_RETRY_WATCHDOG=1
export WORKFLOW_AUTOPILOT=1

if [[ "$(uname -s)" == "Darwin" ]] && command -v caffeinate >/dev/null; then
  caffeinate -imsu -w $$ &
fi

cfg() { python3 -c 'import json,sys
try: print(json.load(open(sys.argv[1])).get(sys.argv[2], ""))
except Exception: print("")' "$CFG" "$1"; }

say_lane() { printf '\n\033[1;36m[lane %s %s]\033[0m %s\n' "$LANE" "$(date +%H:%M)" "$*"; }

echo "$$" > "$LOCKS/lanes/$LANE"
finish_lane() {
  rm -f "$LOCKS/lanes/$LANE"
  if [[ -z "$(ls -A "$LOCKS/lanes" 2>/dev/null)" ]]; then
    rm -f "$LOCKS/autopilot-active"
    say_lane "last lane finished: writing the morning report"
    (cd "$MAIN" && claude -p "/autopilot report" --permission-mode auto --permission-prompts none \
        --max-turns 80 --output-format stream-json --verbose 2>&1 \
      | tee -a "$LOGDIR/report-$(date +%Y%m%d).jsonl" | python3 "$SCRIPTS/stream-view.py")
    "$MAIN/.claude/hooks/notify.sh" park "Autopilot finished. Morning report is in docs/autopilot/." || true
  fi
}
trap finish_lane EXIT

should_stop() {
  [[ -f "$MAIN/.workflow/STOP" ]] && { say_lane "STOP file found"; return 0; }
  [[ -f "$LOCKS/autopilot-weekly-limit" ]] && { say_lane "weekly usage limit reached"; return 0; }
  local until max count
  until="$(cfg until_epoch)"; max="$(cfg max_stories)"
  if [[ -n "$until" && "$(date +%s)" -ge "$until" ]]; then say_lane "time limit reached"; return 0; fi
  count="$(cat "$LOCKS/autopilot-count" 2>/dev/null || echo 0)"
  if [[ -n "$max" && "$max" != "0" && "$count" -ge "$max" ]]; then say_lane "story limit ($max) reached"; return 0; fi
  return 1
}

# Analyse the end of a run log: prints "ok", "ratelimit <resetEpoch> <weekly0|1> <sessionId>", or "error <subtype> <sessionId>".
analyse() {
  python3 - "$1" <<'PYEOF'
import json, sys, time
reset, weekly, sid, result = None, 0, "", None
for line in open(sys.argv[1], encoding="utf-8", errors="replace"):
    try:
        e = json.loads(line)
    except Exception:
        continue
    sid = e.get("session_id") or sid
    if e.get("type") == "rate_limit_event":
        info = e.get("rate_limit_info") or {}
        if info.get("status") == "rejected" and info.get("resetsAt"):
            reset = int(float(info["resetsAt"]))
            kind = str(info.get("rateLimitType") or info.get("type") or "")
            weekly = 1 if ("seven" in kind or "week" in kind or reset - time.time() > 24 * 3600) else 0
    if e.get("type") == "result":
        result = e
if result is not None and not result.get("is_error"):
    print("ok")
elif reset:
    print(f"ratelimit {reset} {weekly} {sid}")
else:
    print(f"error {(result or {}).get('subtype', 'no-result')} {sid}")
PYEOF
}

run_story() {
  local T="$1" WT="$2" LOG prompt resume verdict kind reset weekly sid tries=0
  LOG="$LOGDIR/$T-$(date +%Y%m%d-%H%M%S).jsonl"
  prompt="/autopilot-story $T"
  resume=()
  while (( tries < 4 )); do
    tries=$((tries + 1))
    say_lane "$T: claude -p \"$prompt\" (log: ${LOG#$MAIN/})"
    local turns=()
    [[ -n "$MAX_TURNS" && "$MAX_TURNS" != "0" ]] && turns=(--max-turns "$MAX_TURNS")
    (cd "$WT" && WORKFLOW_AUTOPILOT_STORY="$T" claude -p "$prompt" ${resume[@]+"${resume[@]}"} \
        --permission-mode auto --permission-prompts none ${turns[@]+"${turns[@]}"} \
        --output-format stream-json --verbose 2>&1) \
      | tee -a "$LOG" | python3 "$SCRIPTS/stream-view.py"
    verdict="$(analyse "$LOG")"
    read -r kind reset weekly sid <<<"$verdict"
    case "$kind" in
      ok) return 0 ;;
      ratelimit)
        if [[ "$weekly" == "1" ]]; then
          touch "$LOCKS/autopilot-weekly-limit"
          return 3
        fi
        local wait=$(( reset - $(date +%s) + 60 ))
        (( wait < 60 )) && wait=60
        say_lane "$T: usage limit; sleeping $((wait / 60)) min until it resets"
        sleep "$wait"
        resume=()
        [[ -n "${sid:-}" ]] && resume=(--resume "$sid")
        prompt="Continue /autopilot-story $T from where you stopped (the usage limit has reset)."
        ;;
      *)
        say_lane "$T: run ended with ${reset:-error} (see log)"
        return 2 ;;
    esac
  done
  return 2
}

story_status() {
  python3 -c 'import json,sys
try: print(json.load(open(sys.argv[1])).get("status",""))
except Exception: print("")' "$1/.workflow/stories/$2.json"
}

say_lane "started (max turns per story: ${MAX_TURNS:-unlimited})"
while ! should_stop; do
  git -C "$MAIN" pull -q --ff-only origin main 2>/dev/null || true
  CLAIM="$(python3 "$SCRIPTS/wf.py" claim --lane "$LANE" 2>&1)"
  if [[ $? -ne 0 ]]; then
    READY="$(python3 "$SCRIPTS/wf.py" ready --json 2>/dev/null || echo '{}')"
    RUNNING="$(python3 -c 'import json,sys; print(len(json.loads(sys.argv[1] or "{}").get("running",[])))' "$READY")"
    if [[ "$RUNNING" == "0" ]]; then
      say_lane "nothing ready and nothing running: backlog finished or the rest is parked/blocked"
      break
    fi
    say_lane "waiting: ${CLAIM##*$'\n'}"
    sleep 120
    continue
  fi
  T="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1].splitlines()[-1])["ticket"])' "$CLAIM")"
  WT="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1].splitlines()[-1])["worktree"])' "$CLAIM")"
  count="$(cat "$LOCKS/autopilot-count" 2>/dev/null || echo 0)"; echo $((count + 1)) > "$LOCKS/autopilot-count"

  run_story "$T" "$WT"; rc=$?
  status="$(story_status "$WT" "$T")"
  if [[ "$status" == "done" ]]; then
    say_lane "$T merged"
    (cd "$MAIN" && "$SCRIPTS/story.sh" cleanup "$T") || true
  elif [[ "$status" != "parked" ]]; then
    reason="autopilot run ended without finishing (exit $rc)"
    [[ $rc -eq 3 ]] && reason="weekly usage limit reached mid-story; resume later"
    (cd "$WT" && "$SCRIPTS/story.sh" park "$reason") || true
  else
    say_lane "$T parked"
  fi
done
