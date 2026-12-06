#!/usr/bin/env bash
# Smart Agentic Workflow Kit installer & upgrader (macOS + Linux VM).
#
# Usage:
#   ./install.sh <project-path> --new        # brand-new project
#   ./install.sh <project-path> --existing   # existing codebase, first install
#   ./install.sh <project-path> --upgrade    # project that already has the kit: bring it to this kit version
#   (no flag: --upgrade if the kit is already installed, otherwise auto-detect new vs existing)
#
# Safe to re-run. Kit-owned files (commands, hooks, stages, scripts, guides, templates) are replaced.
# Project files are merged, never clobbered: .workflow/state.json (new fields added, values kept),
# .claude/settings.json (kit hooks replaced, your hooks/env/status line kept), CLAUDE.md (only the
# WORKFLOW-KIT block is replaced), AI_USAGE.md (usage table added). Backups: *.pre-upgrade.bak

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE_DIR="$SCRIPT_DIR/template"
HELP="$SCRIPT_DIR/lib/install_helpers.py"
KIT_VERSION="$(cat "$SCRIPT_DIR/VERSION")"

TARGET_DIR=""
MODE=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --new) MODE="new"; shift ;;
    --existing) MODE="existing"; shift ;;
    --upgrade) MODE="upgrade"; shift ;;
    -h|--help) sed -n 2,14p "$0"; exit 0 ;;
    *)
      if [[ -z "$TARGET_DIR" ]]; then TARGET_DIR="$1"; else echo "ERROR: Unexpected argument '$1'" >&2; exit 1; fi
      shift ;;
  esac
done
if [[ -z "$TARGET_DIR" ]]; then
  echo "Usage: ./install.sh <target-project-path> [--new | --existing | --upgrade]" >&2
  exit 1
fi

mkdir -p "$TARGET_DIR"
TARGET_DIR="$(cd "$TARGET_DIR" && pwd)"
PROJECT_NAME="$(basename "$TARGET_DIR")"

if [[ -z "$MODE" ]]; then
  if [[ -f "$TARGET_DIR/.workflow/state.json" ]]; then
    MODE="upgrade"
  elif [[ -f "$TARGET_DIR/package.json" || -f "$TARGET_DIR/pyproject.toml" || -f "$TARGET_DIR/go.mod" || -f "$TARGET_DIR/Cargo.toml" || -d "$TARGET_DIR/src" || -d "$TARGET_DIR/app" ]]; then
    MODE="existing"
  else
    MODE="new"
  fi
fi

PROJECT_MODE="$MODE"
if [[ "$MODE" == "upgrade" ]]; then
  if [[ ! -f "$TARGET_DIR/.workflow/state.json" ]]; then
    echo "ERROR: $TARGET_DIR has no .workflow/state.json; install first with --new or --existing." >&2
    exit 1
  fi
  PROJECT_MODE="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("project_mode","existing"))' "$TARGET_DIR/.workflow/state.json")"
  OLD_VERSION="$(cat "$TARGET_DIR/.workflow/VERSION" 2>/dev/null || echo "1.x")"
  echo "Upgrading workflow kit in $TARGET_DIR: $OLD_VERSION -> $KIT_VERSION"
else
  echo "Installing workflow kit $KIT_VERSION into $TARGET_DIR (mode: $MODE, project: $PROJECT_NAME)"
fi

# 1. Kit-owned files: replaced on every install/upgrade. Build a manifest so files a later kit drops get pruned.
NEW_MANIFEST="$(mktemp)"
trap 'rm -f "$NEW_MANIFEST"' EXIT
copy_tree() {  # copy_tree <template-relative-dir>
  local rel="$1"
  [[ -d "$TEMPLATE_DIR/$rel" ]] || return 0
  mkdir -p "$TARGET_DIR/$rel"
  cp -R "$TEMPLATE_DIR/$rel/." "$TARGET_DIR/$rel/"
  (cd "$TEMPLATE_DIR" && find "$rel" -type f ! -name '.DS_Store' ! -name '*.pyc' ! -path '*/__pycache__/*') >> "$NEW_MANIFEST"
}
copy_file() {  # copy_file <template-relative-file>
  mkdir -p "$(dirname "$TARGET_DIR/$1")"
  cp "$TEMPLATE_DIR/$1" "$TARGET_DIR/$1"
  echo "$1" >> "$NEW_MANIFEST"
}
copy_tree ".claude/hooks"
copy_tree ".claude/commands"
copy_file ".claude/statusline.sh"
copy_tree ".workflow/stages"
copy_tree ".workflow/ci-templates"
copy_tree ".workflow/scripts"
copy_tree ".workflow/templates"
copy_tree ".workflow/guides"
copy_file ".workflow/compute-offload.md"
copy_file ".workflow/stage-check.sh"
python3 "$HELP" prune "$TARGET_DIR" "$TARGET_DIR/.workflow/kit-manifest.txt" "$NEW_MANIFEST"
sort -u "$NEW_MANIFEST" > "$TARGET_DIR/.workflow/kit-manifest.txt"

# 2. Merged project files.
if [[ -f "$TARGET_DIR/.workflow/models.json" ]]; then
  python3 "$HELP" models "$TARGET_DIR/.workflow/models.json" "$TEMPLATE_DIR/.workflow/models.json"
else
  cp "$TEMPLATE_DIR/.workflow/models.json" "$TARGET_DIR/.workflow/models.json"
fi
echo "  state.json     : $(python3 "$HELP" state "$TARGET_DIR/.workflow/state.json" "$TEMPLATE_DIR/.workflow/state.json" "$PROJECT_NAME" "$PROJECT_MODE")"
mkdir -p "$TARGET_DIR/.claude"
echo "  settings.json  : $(python3 "$HELP" settings "$TARGET_DIR/.claude/settings.json" "$TEMPLATE_DIR/.claude/settings.json")"
echo "  CLAUDE.md      : $(python3 "$HELP" claude-md "$TARGET_DIR/CLAUDE.md" "$TEMPLATE_DIR/CLAUDE.md")"
echo "  AI_USAGE.md    : $(python3 "$HELP" ai-usage "$TARGET_DIR/AI_USAGE.md" "$TEMPLATE_DIR/AI_USAGE.md")"

# 3. Create-if-missing docs.
mkdir -p "$TARGET_DIR/docs/research/domain/sources" "$TARGET_DIR/docs/research/references" "$TARGET_DIR/docs/research/assets" \
         "$TARGET_DIR/docs/research/tech" "$TARGET_DIR/docs/research/ux" "$TARGET_DIR/docs/reviews" "$TARGET_DIR/docs/screenshots"
for f in docs/research/INDEX.md docs/research/references/README.md docs/research/assets/README.md docs/ASSUMPTIONS.md; do
  [[ -f "$TARGET_DIR/$f" ]] || cp "$TEMPLATE_DIR/$f" "$TARGET_DIR/$f"
done

# 4. Version stamp + where the kit lives (the session banner uses it to announce updates).
echo "$KIT_VERSION" > "$TARGET_DIR/.workflow/VERSION"
python3 -c 'import json,sys; json.dump({"path": sys.argv[1]}, open(sys.argv[2], "w")); open(sys.argv[2], "a").write("\n")' \
  "$SCRIPT_DIR" "$TARGET_DIR/.workflow/kit-source.json"

# 5. Permissions.
chmod +x "$TARGET_DIR/.claude/hooks/"*.sh "$TARGET_DIR/.claude/statusline.sh" "$TARGET_DIR/.workflow/stage-check.sh" \
         "$TARGET_DIR/.workflow/scripts/"*.sh "$TARGET_DIR/.workflow/scripts/"*.py

# 6. Git hygiene: local-only files ignored; append-only logs merge without conflicts across parallel stories.
python3 "$HELP" lines "$TARGET_DIR/.gitignore" \
  ".workflow/notifications.log" ".env.vm" ".claude/worktrees/" ".workflow/preview.json" ".workflow/.usage.json" \
  ".workflow/autopilot/logs/" ".workflow/STOP" ".workflow/kit-source.json" "!.workflow/friction.log" "*.pre-upgrade.bak" >/dev/null
python3 "$HELP" lines "$TARGET_DIR/.gitattributes" \
  "AI_USAGE.md merge=union" "docs/ASSUMPTIONS.md merge=union" ".workflow/friction.log merge=union" >/dev/null

# 7. New repo: git init (Stage 0 creates the private GitHub repo and first commit).
if [[ "$MODE" == "new" && ! -d "$TARGET_DIR/.git" ]]; then
  git -C "$TARGET_DIR" init -q -b main
  echo "  -> Initialized new git repository (branch main)."
fi

cat <<EOF

Done (kit $KIT_VERSION).

What changed for you (plain English):
  - Sounds: a loud chime when Claude needs you, a soft one when it finishes, then a spoken summary.
  - Status line at the bottom of Claude Code: stage, ticket, preview link, model, context and usage.
  - Parallel stories (/parallel), Feature Requests (/feature), overnight autopilot (/autopilot), /workflow-retro.
  - Workflow commits never land on local main any more (that caused the PR conflicts).

Next steps:
  1. cd "$TARGET_DIR"
  2. Commit the kit files so story worktrees get them:
       git add .claude .workflow CLAUDE.md AI_USAGE.md docs .gitignore .gitattributes
       git commit -m "chore(workflow): kit $KIT_VERSION"     (from Stage 6 on: .workflow/scripts/commit-state.sh "chore(workflow): kit $KIT_VERSION")
  3. Start Claude Code inside herdr for side-by-side panes:  herdr  then  claude   (guide: .workflow/guides/herdr.md)
  4. Type /status to see where you are, then /next.

Human Action Card: make notifications audible (2 minutes, once per Mac)
  What: allow macOS to show the workflow's banners and play its sounds.
  Why:  without it you miss "Claude needs your input" and work silently stops.
  Steps: open .workflow/guides/macos-notifications.md (System Settings → Notifications → Script Editor → Allow).
  Check: afplay /System/Library/Sounds/Sosumi.aiff   (you should hear it)

Optional: a natural spoken voice instead of the robotic macOS one (once per Mac, ~370 MB, offline):
  .workflow/scripts/tts-setup.sh          then  .workflow/scripts/tts-setup.sh --voices  to pick a voice
EOF
