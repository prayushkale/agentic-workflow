#!/usr/bin/env bash
# Mechanical Stage-Gate Hook for Claude Code (PreToolUse). Runs in EVERY permission mode (incl. auto/bypass).
# - Stages 0-5 (phase_mode == "docs_only"): blocks application code writes & scaffolding.
# - Stages 6+ / bug / maintenance: code edits need a ticket (from the branch name feat|fix|chore/<TICKET>-slug,
#   or state.json active_ticket) and must not happen on main/master.
# - Never commit on local main once Story 0 has started (local main must never diverge from origin/main);
#   workflow-state commits on main go through .workflow/scripts/commit-state.sh, which branches + PRs.
# - Production deploys are blocked outside Stage 14.
# - Autopilot runs (WORKFLOW_AUTOPILOT=1) additionally may not start paid compute or use admin merges.
# Exit 0 = allow, Exit 2 = hard block with explanation fed back to Claude.

set -euo pipefail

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
import shlex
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
completed = state.get("completed_stages", []) or []
autopilot = os.environ.get("WORKFLOW_AUTOPILOT") == "1"

# Workflow bookkeeping files are always writable so transitions and logging never deadlock.
META_PATHS = [
    ".workflow/state.json", ".workflow/stories/**", ".workflow/backlog.json", ".workflow/friction.log",
    ".workflow/preview.json", "AI_USAGE.md", "CLAUDE.md", "DESIGN.md", "docs/**", "specs/**", ".specify/**", "task.txt",
]
allowed_patterns = list(dict.fromkeys((state.get("allowed_write_paths") or []) + META_PATHS))

# Once Story 0 has begun, origin/main is protected and local main must never get its own commits.
main_protected = phase_mode != "docs_only" or "06-story-0-foundation" in completed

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

def git_branch(path: str) -> str:
    try:
        return subprocess.check_output(
            ["git", "-C", path, "rev-parse", "--abbrev-ref", "HEAD"],
            stderr=subprocess.DEVNULL, text=True,
        ).strip()
    except Exception:
        return ""

def ticket_from_branch(branch: str) -> str:
    m = re.match(r"^(?:feat|fix|chore)/([A-Za-z]+-\d+)", branch or "")
    return m.group(1).upper() if m else ""

def git_dir_for_command(cmd: str) -> str:
    """Best effort: which checkout does this git command act on? (-C <path> or a leading `cd <path> &&`)."""
    m = re.search(r"\bgit\s+-C\s+(\S+)", cmd)
    if m:
        p = m.group(1).strip("'\"")
        return p if os.path.isabs(p) else os.path.join(project_root, p)
    m = re.match(r"^\s*cd\s+(\S+)\s*&&", cmd)
    if m:
        p = os.path.expanduser(m.group(1).strip("'\""))
        return p if os.path.isabs(p) else os.path.join(project_root, p)
    return project_root

def target_of(tool_input) -> str:
    return tool_input.get("file_path") or tool_input.get("path") or tool_input.get("notebook_path") or ""

# --- 0. RULES FOR EVERY STAGE (Bash) ---
if tool_name == "Bash":
    cmd = (tool_input.get("command") or "").strip()

    if re.search(r"(^|[;&|\s])git\s+(-C\s+\S+\s+)?push\b[^\n]*(\s--force(?!-with-lease)|\s-f\b)[^\n]*\b(main|master)\b", cmd) or \
       re.search(r"(^|[;&|\s])git\s+(-C\s+\S+\s+)?push\b[^\n]*\s\+(main|master)\b", cmd):
        block("Force-pushing main/master is never allowed by the workflow.")

    if main_protected and re.search(r"(^|[;&|\s])git\s+(-C\s+\S+\s+)?commit\b", cmd):
        branch = git_branch(git_dir_for_command(cmd))
        if branch in ("main", "master"):
            block(
                f"Refused `git commit` on local '{branch}' (stage '{current_stage}').\n"
                "Local main must never get its own commits once Story 0 has started; that is what caused PR conflicts.\n"
                "- Story work: commit on the story branch (feat|fix|chore/<TICKET>-slug) in its worktree.\n"
                "- Workflow state/doc changes on main: run `.workflow/scripts/commit-state.sh \"<message>\" <paths...>` "
                "(it creates a short-lived chore/workflow-* branch, opens a PR and auto-merges it)."
            )

    if autopilot:
        if re.search(r"(^|[;&|\s/])(agent37-run\.py|modal-run\.py)\b", cmd) or re.search(r"(^|[;&|\s])modal\s+run\b", cmd):
            block("Autopilot may not start paid remote compute (Agent 37 / Modal). Park this story with "
                  "`.workflow/scripts/story.sh park \"needs paid compute: <what>\"` and stop.")
        if re.search(r"(^|[;&|\s])gh\s+pr\s+merge\b[^\n]*--admin\b", cmd):
            block("Autopilot may not bypass branch rules with `gh pr merge --admin`. Use `.workflow/scripts/story.sh merge`.")
        if re.search(r"(^|[;&|\s])gh\s+(repo\s+delete|api\s+[^\n]*-X\s*DELETE)\b", cmd):
            block("Autopilot may not delete repositories or GitHub resources.")

# --- 1. DOCS-ONLY GATE (Stages 0 - 5) ---
if phase_mode == "docs_only":
    if tool_name in ("Write", "Edit", "MultiEdit", "NotebookEdit"):
        target = target_of(tool_input)
        rel = to_rel_path(target)
        if rel.startswith("../"):
            block(f"Stage '{current_stage}' is in docs_only mode. Refusing to write outside project root: {target}")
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

# --- 2. CODE LOCKED TO TICKET & FEATURE BRANCH (Stages 6+, /bug, maintenance) ---
if phase_mode in ("code_locked_to_ticket", "release"):
    if tool_name in ("Write", "Edit", "MultiEdit", "NotebookEdit"):
        target = target_of(tool_input)
        rel = to_rel_path(target)
        if matches_allowed(rel, META_PATHS):
            sys.exit(0)

        # Edits inside a story worktree are judged by that worktree's branch.
        abs_target = target if os.path.isabs(target) else os.path.join(project_root, target)
        check_dir = os.path.dirname(os.path.realpath(abs_target)) or project_root
        while check_dir and not os.path.isdir(check_dir):
            check_dir = os.path.dirname(check_dir)
        branch = git_branch(check_dir) or git_branch(project_root)
        ticket = ticket_from_branch(branch) or (state.get("active_ticket") or "").strip()

        if branch in ("main", "master"):
            block(
                f"Refused to edit '{rel}' directly on '{branch}'.\n"
                f"Create the story's worktree first: `.workflow/scripts/story.sh start <TICKET> <short-slug>` "
                f"(branch feat/<ticket>-<slug>; use fix/ for bugs)."
            )
        if not ticket and phase_mode == "code_locked_to_ticket":
            block(
                f"Current stage is '{current_stage}' (mode: {phase_mode}), but no Linear ticket is active.\n"
                f"Work on a branch named feat|fix|chore/<TICKET>-<slug> (e.g. feat/eng-12-login) "
                f"or set one with `.workflow/stage-check.sh set-ticket <ID>`."
            )
        sys.exit(0)

    if tool_name == "Bash" and phase_mode == "code_locked_to_ticket":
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

    if tool_name == "Bash" and phase_mode == "release" and autopilot:
        block("Autopilot never runs Stage 14 (release). Stop and leave this for the human.")

sys.exit(0)
PYEOF
