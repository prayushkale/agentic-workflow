#!/usr/bin/env bash
# Deterministic stage gate verifier & state transition helper.
# Usage:
#   .workflow/stage-check.sh verify                   -> Check if current stage outputs exist and git is clean
#   .workflow/stage-check.sh advance [target]         -> Verify & advance .workflow/state.json to next stage
#   .workflow/stage-check.sh revisit <stage> [reason] -> Rewind cleanly to an earlier stage (saves return_stage!)
#   .workflow/stage-check.sh resume                   -> Return to saved return_stage after completing a revisit
#   .workflow/stage-check.sh set-ticket <ID> [title]  -> Set active Linear ticket in state.json

set -euo pipefail

CMD="${1:-verify}"
ARG2="${2:-}"
ARG3="${3:-}"

PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
STATE_FILE="$PROJECT_ROOT/.workflow/state.json"
MODELS_FILE="$PROJECT_ROOT/.workflow/models.json"

if [[ ! -f "$STATE_FILE" || ! -f "$MODELS_FILE" ]]; then
  echo "ERROR: Missing .workflow/state.json or .workflow/models.json" >&2
  exit 1
fi

python3 - "$PROJECT_ROOT" "$STATE_FILE" "$MODELS_FILE" "$CMD" "$ARG2" "$ARG3" <<'PYEOF'
import datetime
import json
import os
import subprocess
import sys

project_root, state_file, models_file, cmd, arg2, arg3 = sys.argv[1:7]

with open(state_file, "r", encoding="utf-8") as f:
    state = json.load(f)
with open(models_file, "r", encoding="utf-8") as f:
    models = json.load(f)["stages"]

cur = state["current_stage"]
cur_meta = models.get(cur, {})

def save_state():
    with open(state_file, "w", encoding="utf-8") as f:
        json.dump(state, f, indent=2)
        f.write("\n")

def check_outputs():
    missing = []
    for req in cur_meta.get("required_outputs", []):
        full = os.path.join(project_root, req)
        if not os.path.exists(full):
            missing.append(req)
    return missing

def git_dirty_files():
    try:
        out = subprocess.check_output(
            ["git", "-C", project_root, "status", "--porcelain"],
            stderr=subprocess.DEVNULL,
            text=True,
        ).strip()
        if not out:
            return []
        dirty = []
        for line in out.splitlines():
            path = line[3:].strip()
            if path in (".workflow/notifications.log",):
                continue
            dirty.append(line)
        return dirty
    except Exception:
        return []

if cmd == "set-ticket":
    if not arg2:
        print("Usage: stage-check.sh set-ticket <LINEAR-ID> [Story Title]", file=sys.stderr)
        sys.exit(1)
    state["active_ticket"] = arg2
    if arg3:
        state["active_story_title"] = arg3
    save_state()
    print(f"Updated active_ticket = {arg2}")
    sys.exit(0)

if cmd == "verify":
    missing = check_outputs()
    dirty = git_dirty_files()
    print(f"Current Stage : {cur} ({cur_meta.get('name', cur)})")
    if state.get("return_stage"):
        print(f"REVISIT MODE  : Will return to '{state['return_stage']}' when you run /resume")
    if missing:
        print(f"MISSING FILES : {', '.join(missing)}")
    else:
        print("REQUIRED FILES: OK")
    if dirty:
        print(f"UNCOMMITTED   : {len(dirty)} file(s) need commit before advancing")
        for d in dirty[:10]:
            print(f"  {d}")
    else:
        print("GIT STATUS    : Clean")
    sys.exit(1 if (missing or dirty) else 0)

if cmd == "revisit":
    target = arg2
    reason = arg3 or "Iterative refinement requested by user"
    if not target or target not in models:
        valid = ", ".join(models.keys())
        print(f"ERROR: Provide a valid stage to revisit.\nValid stages: {valid}", file=sys.stderr)
        sys.exit(1)

    # Save return point only if not already in a nested revisit
    if not state.get("return_stage"):
        state["return_stage"] = cur
        state["return_phase_mode"] = state.get("phase_mode", "docs_only")
        state["return_ticket"] = state.get("active_ticket", "")
        state["return_story_title"] = state.get("active_story_title", "")

    tgt_meta = models[target]
    state["current_stage"] = target
    state["phase_mode"] = tgt_meta.get("phase_mode", "docs_only")
    state.setdefault("revisit_history", []).append({
        "timestamp": datetime.datetime.now().isoformat(timespec="seconds"),
        "from_stage": cur,
        "to_stage": target,
        "reason": reason,
    })
    save_state()
    print(f"REVISITING: {cur} -> {target} ({tgt_meta['name']})")
    print(f"SAVED RETURN POINT: {state['return_stage']}")
    print(f"SAFETY LOCK: {state['phase_mode']}")
    print(f"RECOMMENDED MODEL: /model {tgt_meta['model']} (effort: {tgt_meta['effort']})")
    print("NEXT STEP: Run /clear, type /next to refine this stage, and run /resume when done to return.")
    sys.exit(0)

if cmd == "resume":
    ret = state.get("return_stage", "")
    if not ret or ret not in models:
        print("ERROR: No saved return_stage found. Use /advance instead.", file=sys.stderr)
        sys.exit(1)

    missing = check_outputs()
    if missing:
        print(f"CANNOT RESUME: Missing required outputs for {cur}: {', '.join(missing)}", file=sys.stderr)
        sys.exit(1)

    ret_meta = models[ret]
    state["current_stage"] = ret
    state["phase_mode"] = state.get("return_phase_mode") or ret_meta.get("phase_mode", "code_locked_to_ticket")
    state["active_ticket"] = state.get("return_ticket", "")
    state["active_story_title"] = state.get("return_story_title", "")
    state["return_stage"] = ""
    state["return_phase_mode"] = ""
    state["return_ticket"] = ""
    state["return_story_title"] = ""
    save_state()
    print(f"RESUMED: {cur} -> {ret} ({ret_meta['name']})")
    print(f"SAFETY LOCK: {state['phase_mode']} | ACTIVE TICKET: {state['active_ticket'] or '(none)'}")
    print(f"RECOMMENDED MODEL: /model {ret_meta['model']} (effort: {ret_meta['effort']})")
    print("NEXT STEP: Commit updated state/docs, run /clear, and type /next.")
    sys.exit(0)

if cmd == "advance":
    missing = check_outputs()
    if missing:
        print(f"CANNOT ADVANCE: Missing required outputs for {cur}: {', '.join(missing)}", file=sys.stderr)
        sys.exit(1)

    if arg2:
        nxt = arg2
    else:
        if cur == "00-init":
            nxt = cur_meta["next_stage_existing"] if state.get("project_mode") == "existing" else cur_meta["next_stage_new"]
        else:
            nxt = cur_meta.get("next_stage", "maintenance")

    if nxt not in models:
        print(f"CANNOT ADVANCE: Unknown target stage '{nxt}'", file=sys.stderr)
        sys.exit(1)

    if cur not in state.get("completed_stages", []):
        state.setdefault("completed_stages", []).append(cur)

    nxt_meta = models[nxt]
    state["current_stage"] = nxt
    state["phase_mode"] = nxt_meta.get("phase_mode", "docs_only")

    if nxt in ("07-implement-story", "14-release", "maintenance"):
        state["active_ticket"] = ""
        state["active_story_title"] = ""

    save_state()

    print(f"ADVANCED: {cur} -> {nxt} ({nxt_meta['name']})")
    print(f"PHASE MODE: {state['phase_mode']}")
    print(f"RECOMMENDED MODEL: /model {nxt_meta['model']} (effort: {nxt_meta['effort']})")
    if state.get("return_stage"):
        print(f"NOTE: You are in a revisit loop (return_stage = {state['return_stage']}). Run /resume whenever ready to jump back.")
    print("NEXT STEP: Commit .workflow/state.json, run /clear, then type /next.")
    sys.exit(0)

print(f"Unknown command: {cmd}", file=sys.stderr)
sys.exit(1)
PYEOF
