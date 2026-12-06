#!/usr/bin/env bash
# Stop hook: in autopilot story runs only (WORKFLOW_AUTOPILOT_STORY=<TICKET>), refuse to let the session end
# until the story file says "done" (merged) or "parked". Daytime/interactive sessions are never affected.
# Claude Code caps consecutive Stop-hook continuations (8, reset whenever a tool runs), and autopilot.sh
# bounds every run with --max-turns, so this cannot loop forever.
set -eo pipefail

TICKET="${WORKFLOW_AUTOPILOT_STORY:-}"
[[ -z "$TICKET" ]] && exit 0

ROOT="${CLAUDE_PROJECT_DIR:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
STORY="$ROOT/.workflow/stories/$TICKET.json"

STATUS="$(python3 -c 'import json,sys
try: print(json.load(open(sys.argv[1])).get("status",""))
except Exception: print("")' "$STORY")"

case "$STATUS" in
  done|parked) exit 0 ;;
esac

python3 -c 'import json,sys
t=sys.argv[1]; s=sys.argv[2] or "missing"
print(json.dumps({"decision":"block","reason":
 f"Autopilot: story {t} is not finished (status: {s}). Continue /autopilot-story {t} from where you stopped. "
 f"It ends ONLY when `.workflow/scripts/story.sh merge` has merged the PR (status done) or you ran "
 f"`.workflow/scripts/story.sh park \"<reason>\"` because a merge-bar item failed {3} times, needs a human, "
 f"paid compute, or an unexpected conflict. Never ask the user a question: pick your recommended option and "
 f"log it as an autopilot-decision row in docs/ASSUMPTIONS.md."}))' "$TICKET" "$STATUS"
exit 0
