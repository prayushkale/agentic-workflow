#!/usr/bin/env bash
# Lightweight SessionStart banner: displays current stage, safety lock, recommended model, and next step.
# Keeps context overhead tiny (< 10 lines).

set -euo pipefail

PROJECT_ROOT="${CLAUDE_PROJECT_DIR:-}"
if [[ -z "$PROJECT_ROOT" ]]; then
  PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
fi

STATE_FILE="$PROJECT_ROOT/.workflow/state.json"
MODELS_FILE="$PROJECT_ROOT/.workflow/models.json"

if [[ ! -f "$STATE_FILE" ]]; then
  exit 0
fi

python3 - "$STATE_FILE" "$MODELS_FILE" "$PROJECT_ROOT" <<'PYEOF'
import json
import os
import subprocess
import sys

state_file, models_file, project_root = sys.argv[1], sys.argv[2], sys.argv[3]

try:
    with open(state_file, "r", encoding="utf-8") as f:
        state = json.load(f)
except Exception:
    sys.exit(0)

models = {}
if os.path.exists(models_file):
    try:
        with open(models_file, "r", encoding="utf-8") as f:
            models = json.load(f).get("stages", {})
    except Exception:
        pass

stage = state.get("current_stage", "00-init")
stage_info = models.get(stage, {})
stage_name = stage_info.get("name", stage)
rec_model = stage_info.get("model", "sonnet")
rec_effort = stage_info.get("effort", "medium")
phase_mode = state.get("phase_mode", "docs_only")
ticket = state.get("active_ticket") or "(none)"
proj_mode = state.get("project_mode", "new")

env_hint = "VM/SSH (prioritize treg.to)" if os.environ.get("SSH_CONNECTION") or os.uname().sysname == "Linux" else "Local Mac"

try:
    branch = subprocess.check_output(
        ["git", "-C", project_root, "rev-parse", "--abbrev-ref", "HEAD"],
        stderr=subprocess.DEVNULL,
        text=True,
    ).strip()
except Exception:
    branch = "uninitialized"

print("============================================================")
print(f" WORKFLOW STAGE : {stage_name}")
if state.get("return_stage"):
    print(f" REVISIT ACTIVE : Will return to '{state['return_stage']}' via /resume")
print(f" SAFETY LOCK    : {phase_mode} | Project: {proj_mode} | Branch: {branch}")
print(f" LINEAR TICKET  : {ticket} | Env: {env_hint}")
print(f" MODEL TARGET   : {rec_model.upper()} (effort: {rec_effort}) | Context cap: <35%")
print(" NEXT COMMAND   : /next | /advance | /offload | /revisit <stage> | /resume | /bug")
print("============================================================")
PYEOF
