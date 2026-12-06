#!/usr/bin/env bash
# Start AUTOPILOT: preflight checks, then one lane per herdr pane (each lane = autopilot.sh loop).
# Run this YOURSELF from the project's main checkout, ideally inside herdr:
#   .workflow/scripts/autopilot-start.sh [--lanes N] [--until HH:MM] [--max-stories N]
# (In Claude Code you can type:  ! .workflow/scripts/autopilot-start.sh --until 07:00 )
# Stop: /autopilot off   or   touch .workflow/STOP   (each lane finishes its current story, then stops)
set -uo pipefail

SCRIPTS="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MAIN="$(cd "$SCRIPTS/../.." && pwd)"
COMMON="$(git -C "$MAIN" rev-parse --path-format=absolute --git-common-dir)"
LOCKS="$COMMON/workflow-locks"
mkdir -p "$LOCKS/lanes" "$MAIN/.workflow/autopilot/logs"

LANES=""; UNTIL=""; MAX=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --lanes) LANES="$2"; shift 2 ;;
    --until) UNTIL="$2"; shift 2 ;;
    --max-stories) MAX="$2"; shift 2 ;;
    -h|--help) sed -n 2,6p "$0"; exit 0 ;;
    *) echo "Unknown option $1" >&2; exit 1 ;;
  esac
done

problems=()
check() { if eval "$2"; then printf '  \033[32m✓\033[0m %s\n' "$1"; else printf '  \033[31m✗\033[0m %s\n' "$1"; problems+=("$1: $3"); fi; }

echo "Autopilot preflight"
check "main checkout is on branch main" '[[ "$(git -C "$MAIN" rev-parse --abbrev-ref HEAD)" == main ]]' "git -C \"$MAIN\" checkout main"
check "main checkout has no uncommitted changes" '[[ -z "$(git -C "$MAIN" status --porcelain --untracked-files=no)" ]]' "commit or stash them"
check "private GitHub repo (origin) exists" 'git -C "$MAIN" remote get-url origin >/dev/null 2>&1' "Stage 0 creates it: gh repo create <name> --private --source=. --remote=origin --push"
check "GitHub CLI logged in" 'gh auth status >/dev/null 2>&1' "gh auth login"
check "Story 0 (foundation) is merged" 'python3 -c "import json,sys; sys.exit(0 if \"06-story-0-foundation\" in json.load(open(\"$MAIN/.workflow/state.json\")).get(\"completed_stages\",[]) else 1)"' "finish Story 0 interactively first (/next in Stage 6, then /advance)"
check "story backlog exists (.workflow/backlog.json)" '[[ -s "$MAIN/.workflow/backlog.json" ]]' "Stage 5 writes it"
check "claude CLI available" 'command -v claude >/dev/null' "install Claude Code"
check "herdr available (one pane per lane)" '[[ "${HERDR_ENV:-}" == 1 ]] && command -v herdr >/dev/null' "start herdr and run this from a herdr pane (see .workflow/guides/herdr.md); without it lanes run in the background"

if [[ -n "${ANTHROPIC_API_KEY:-}" ]]; then
  echo "  ! ANTHROPIC_API_KEY is set in this shell: autopilot unsets it for its runs so they use your subscription."
fi

hard=()
for p in "${problems[@]+"${problems[@]}"}"; do [[ "$p" != herdr* ]] && hard+=("$p"); done
if [[ ${#hard[@]} -gt 0 ]]; then
  echo; echo "Fix these first:"; for p in "${hard[@]}"; do echo "  - $p"; done
  exit 1
fi

[[ -z "$LANES" ]] && LANES="$(python3 -c 'import json,sys
try: print(json.load(open(sys.argv[1])).get("workflow",{}).get("max_parallel_stories",3))
except Exception: print(3)' "$MAIN/.workflow/models.json")"

UNTIL_EPOCH=""
if [[ -n "$UNTIL" ]]; then
  UNTIL_EPOCH="$(python3 -c 'import datetime,sys
h,m=map(int,sys.argv[1].split(":")); n=datetime.datetime.now(); t=n.replace(hour=h,minute=m,second=0,microsecond=0)
t = t if t>n else t+datetime.timedelta(days=1); print(int(t.timestamp()))' "$UNTIL")"
fi

python3 - "$LOCKS/autopilot.json" "$LANES" "$UNTIL_EPOCH" "${MAX:-0}" <<'PYEOF'
import json, sys, time
path, lanes, until, mx = sys.argv[1:5]
json.dump({"started": int(time.time()), "lanes": int(lanes), "until_epoch": until, "max_stories": int(mx)},
          open(path, "w"), indent=2)
PYEOF
rm -f "$MAIN/.workflow/STOP" "$LOCKS/autopilot-weekly-limit"
echo 0 > "$LOCKS/autopilot-count"
touch "$LOCKS/autopilot-active"

echo
echo "Starting $LANES lane(s)${UNTIL:+ until $UNTIL}${MAX:+, max $MAX stories}. Stop anytime: touch .workflow/STOP"
if [[ "${HERDR_ENV:-}" == 1 ]] && command -v herdr >/dev/null; then
  prev=""
  for i in $(seq 1 "$LANES"); do
    if [[ -z "$prev" ]]; then
      res="$(herdr pane split --current --direction right --cwd "$MAIN" --no-focus 2>/dev/null)"
    else
      res="$(herdr pane split "$prev" --direction down --cwd "$MAIN" --no-focus 2>/dev/null)"
    fi
    pane="$(python3 -c 'import json,sys
try:
    d=json.loads(sys.argv[1]); r=d.get("result",d); p=r.get("pane",r); print(p.get("pane_id") or p.get("id") or "")
except Exception: print("")' "$res")"
    if [[ -z "$pane" ]]; then
      echo "Could not open a herdr pane (output: $res). Run lane $i yourself: $SCRIPTS/autopilot.sh $i"; continue
    fi
    herdr pane rename "$pane" "autopilot lane $i" >/dev/null 2>&1 || true
    herdr pane run "$pane" "$SCRIPTS/autopilot.sh $i"
    prev="$pane"
    sleep 2
  done
  echo "Lanes are running in the panes beside this one."
else
  for i in $(seq 1 "$LANES"); do
    nohup "$SCRIPTS/autopilot.sh" "$i" > "$MAIN/.workflow/autopilot/logs/lane-$i.out" 2>&1 &
    echo "Lane $i running in background (pid $!). Watch: tail -f .workflow/autopilot/logs/lane-$i.out"
  done
fi
