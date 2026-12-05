#!/usr/bin/env bash
# Mechanical Stage-Gate Hook for Claude Code (PreToolUse)
# - Blocks application code writes & scaffolding during Stages 0-5 (phase_mode == "docs_only")
# - Blocks code writes on main/master or without an active Linear ticket during Stages 6-13 & /bug
# Exit 0 = allow, Exit 2 = hard block with explanation fed back to Claude.

set -euo pipefail

# Locate project root containing .workflow/state.json
PROJECT_ROOT="${CLAUDE_PROJECT_DIR:-}"
if [[ -z "$PROJECT_ROOT" ]]; then
  PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
fi

STATE_FILE="$PROJECT_ROOT/.workflow/state.json"
if [[ ! -f "$STATE_FILE" ]]; then
  exit 0
fi

PAYLOAD="$(cat)"

python3 - "$PROJECT_ROOT" "$STATE_FILE" "$PAYLOAD" <<'PYEOF'
import fnmatch
import json
import os
import re
import subprocess
import sys

project_root = os.path.realpath(sys.argv[1])
state_file = sys.argv[2]
raw_payload = sys.argv[3]

try:
    payload = json.loads(raw_payload) if raw_payload.strip() else {}
except Exception:
    sys.exit(0)

try:
    with open(state_file, "r", encoding="utf-8") as f:
        state = json.load(f)
except Exception:
    sys.exit(0)

tool_name = payload.get("tool_name", "")
tool_input = payload.get("tool_input", {}) or {}
phase_mode = state.get("phase_mode", "docs_only")
current_stage = state.get("current_stage", "unknown")
active_ticket = (state.get("active_ticket") or "").strip()
allowed_patterns = state.get("allowed_write_paths", [
    "docs/**", "specs/**", ".specify/**", ".workflow/state.json",
    "DESIGN.md", "AI_USAGE.md", "CLAUDE.md", "task.txt"
])

def block(reason: str):
    sys.stderr.write(f"\n[STAGE-GATE BLOCKED]\n{reason}\n")
    sys.exit(2)

def to_rel_path(raw_path: str) -> str:
    if not raw_path:
        return ""
    abs_p = raw_path if os.path.isabs(raw_path) else os.path.join(project_root, raw_path)
    abs_p = os.path.realpath(abs_p)
    try:
        rel = os.path.relpath(abs_p, project_root)
    except ValueError:
        return raw_path
    return rel.replace("\\", "/")

def matches_allowed(rel_path: str, patterns) -> bool:
    for pat in patterns:
        if pat.endswith("/**"):
            prefix = pat[:-3].rstrip("/")
            if rel_path == prefix or rel_path.startswith(prefix + "/"):
                return True
        if fnmatch.fnmatch(rel_path, pat):
            return True
    return False

def get_git_branch() -> str:
    try:
        out = subprocess.check_output(
            ["git", "-C", project_root, "rev-parse", "--abbrev-ref", "HEAD"],
            stderr=subprocess.DEVNULL,
            text=True,
        ).strip()
        return out
    except Exception:
        return ""

# --- 1. DOCS-ONLY GATE (Stages 0 - 5) ---
if phase_mode == "docs_only":
    if tool_name in ("Write", "Edit", "MultiEdit", "NotebookEdit"):
        target = (
            tool_input.get("file_path")
            or tool_input.get("path")
            or tool_input.get("notebook_path")
            or ""
        )
        rel = to_rel_path(target)
        if rel.startswith("../"):
            block(
                f"Stage '{current_stage}' is in docs_only mode. Refusing to write outside project root: {target}"
            )
        if not matches_allowed(rel, allowed_patterns):
            block(
                f"Current stage is '{current_stage}' (mode: docs_only).\n"
                f"Refused to write '{rel}'. Application code and scaffolding are LOCKED until Stage 6.\n"
                f"Allowed paths right now: {', '.join(allowed_patterns)}\n"
                f"Finish the current stage's doc/design artifacts and wait for the user to run /advance."
            )
        sys.exit(0)

    if tool_name == "Bash":
        cmd = (tool_input.get("command") or "").strip()
        # Block scaffolding, package installation, deployment, or code creation via shell
        blocked_regexes = [
            (r"(^|[;&|\s])(npm|pnpm|yarn|bun)\s+(init|install|i|add|create|run\s+build|run\s+dev)\b",
             "Package install / scaffolding commands are locked in docs_only mode."),
            (r"(^|[;&|\s])npx\s+create-",
             "Project scaffolding (npx create-*) is locked in docs_only mode."),
            (r"(^|[;&|\s])wrangler\s+(init|deploy|dev|d1|r2|kv)\b",
             "Cloudflare Wrangler scaffolding/deploy commands are locked in docs_only mode."),
            (r"(^|[;&|\s])modal\s+deploy\b",
             "Modal production deployments (modal deploy) are locked in docs_only mode."),
            (r"(^|[;&|\s])(pip|pip3|uv|poetry)\s+install\b",
             "Package install commands are locked in docs_only mode."),
            (r"(^|[;&|\s])(cargo\s+init|go\s+mod\s+init|rails\s+new|django-admin\s+startproject)\b",
             "Framework scaffolding is locked in docs_only mode."),
            (r"(^|[;&|\s])(mkdir|touch|cp|mv)\s+[^\n]*\b(src|app|packages|workers|functions|components|pages)/?",
             "Creating application source directories/files is locked in docs_only mode."),
            (r"(>|>>|\btee\b)\s*['\"]?(src/|app/|package\.json|tsconfig\.json|wrangler\.|vite\.config|next\.config)",
             "Writing application code/config via shell redirection is locked in docs_only mode."),
        ]
        for pattern, msg in blocked_regexes:
            if re.search(pattern, cmd):
                block(
                    f"Current stage is '{current_stage}' (mode: docs_only).\n"
                    f"{msg}\n"
                    f"Command blocked: {cmd}\n"
                    f"Complete the current planning/design stage and wait for the user to run /advance."
                )
        sys.exit(0)

# --- 2. CODE LOCKED TO TICKET & FEATURE BRANCH (Stages 6 - 13 & /bug) ---
if phase_mode == "code_locked_to_ticket":
    if tool_name in ("Write", "Edit", "MultiEdit", "NotebookEdit"):
        target = (
            tool_input.get("file_path")
            or tool_input.get("path")
            or tool_input.get("notebook_path")
            or ""
        )
        rel = to_rel_path(target)
        # Always allow workflow state & docs updates so transitions and logging never deadlock
        meta_allowed = [".workflow/state.json", "AI_USAGE.md", "docs/**", "specs/**", "DESIGN.md", "CLAUDE.md"]
        if matches_allowed(rel, meta_allowed):
            sys.exit(0)

        if not active_ticket:
            block(
                f"Current stage is '{current_stage}' (mode: code_locked_to_ticket), "
                f"but 'active_ticket' is empty in .workflow/state.json.\n"
                f"Set active_ticket to the Linear issue ID (e.g. ENG-12) before editing '{rel}'."
            )

        branch = get_git_branch()
        if branch in ("main", "master"):
            block(
                f"Refused to edit '{rel}' directly on '{branch}'.\n"
                f"Active ticket: {active_ticket}.\n"
                f"Create an isolated git worktree or feature branch first (e.g. feat/{active_ticket.lower()}-short-slug or fix/{active_ticket.lower()}-short-slug)."
            )
        sys.exit(0)

    if tool_name == "Bash":
        cmd = (tool_input.get("command") or "").strip()
        prod_deploy_patterns = [
            r"(^|[;&|\s])wrangler\s+deploy\b",
            r"(^|[;&|\s])vercel\b[^\n]*--prod\b",
            r"(^|[;&|\s])modal\s+deploy\b",
            r"(^|[;&|\s])gh\s+workflow\s+run\s+deploy-",
        ]
        for pat in prod_deploy_patterns:
            if re.search(pat, cmd):
                block(
                    f"Production deploy command blocked during stage '{current_stage}'.\n"
                    f"Production deployments are ONLY allowed in Stage 14 (release) or via GitHub Actions manual approval after explicit user confirmation."
                )
        sys.exit(0)

sys.exit(0)
PYEOF
