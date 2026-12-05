#!/usr/bin/env bash
# Reusable Smart Agentic Workflow Installer (macOS + Linux VM)
# Works for BOTH brand-new (greenfield) AND existing (brownfield) projects.
#
# Usage:
#   ./install.sh /path/to/project [--new | --existing]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE_DIR="$SCRIPT_DIR/template"

TARGET_DIR=""
MODE=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --new)
      MODE="new"
      shift
      ;;
    --existing)
      MODE="existing"
      shift
      ;;
    -h|--help)
      echo "Usage: ./install.sh <target-project-path> [--new | --existing]"
      exit 0
      ;;
    *)
      if [[ -z "$TARGET_DIR" ]]; then
        TARGET_DIR="$1"
      else
        echo "ERROR: Unexpected argument '$1'" >&2
        exit 1
      fi
      shift
      ;;
  esac
done

if [[ -z "$TARGET_DIR" ]]; then
  echo "Usage: ./install.sh <target-project-path> [--new | --existing]" >&2
  exit 1
fi

mkdir -p "$TARGET_DIR"
TARGET_DIR="$(cd "$TARGET_DIR" && pwd)"
PROJECT_NAME="$(basename "$TARGET_DIR")"

# Auto-detect new vs existing if flag not passed
if [[ -z "$MODE" ]]; then
  if [[ -f "$TARGET_DIR/package.json" || -f "$TARGET_DIR/pyproject.toml" || -f "$TARGET_DIR/go.mod" || -f "$TARGET_DIR/Cargo.toml" || -d "$TARGET_DIR/src" || -d "$TARGET_DIR/app" ]]; then
    MODE="existing"
  else
    MODE="new"
  fi
fi

echo "Installing Smart Agentic Workflow into: $TARGET_DIR"
echo "Detected mode: $MODE | Project name: $PROJECT_NAME"

# 1. Copy .workflow/ (preserve existing state.json if already installed)
mkdir -p "$TARGET_DIR/.workflow/stages" "$TARGET_DIR/.workflow/ci-templates" "$TARGET_DIR/.workflow/scripts"
cp -R "$TEMPLATE_DIR/.workflow/stages/." "$TARGET_DIR/.workflow/stages/"
cp -R "$TEMPLATE_DIR/.workflow/ci-templates/." "$TARGET_DIR/.workflow/ci-templates/"
cp -R "$TEMPLATE_DIR/.workflow/scripts/." "$TARGET_DIR/.workflow/scripts/"
cp "$TEMPLATE_DIR/.workflow/models.json" "$TARGET_DIR/.workflow/models.json"
cp "$TEMPLATE_DIR/.workflow/compute-offload.md" "$TARGET_DIR/.workflow/compute-offload.md"
cp "$TEMPLATE_DIR/.workflow/stage-check.sh" "$TARGET_DIR/.workflow/stage-check.sh"

if [[ ! -f "$TARGET_DIR/.workflow/state.json" ]]; then
  cp "$TEMPLATE_DIR/.workflow/state.json" "$TARGET_DIR/.workflow/state.json"
  python3 - "$TARGET_DIR/.workflow/state.json" "$PROJECT_NAME" "$MODE" <<'PYEOF'
import json, sys
path, name, mode = sys.argv[1], sys.argv[2], sys.argv[3]
with open(path, "r", encoding="utf-8") as f:
    st = json.load(f)
st["project_name"] = name
st["project_mode"] = mode
with open(path, "w", encoding="utf-8") as f:
    json.dump(st, f, indent=2)
    f.write("\n")
PYEOF
else
  echo "  -> Existing .workflow/state.json preserved."
fi

# 2. Copy .claude/hooks and .claude/commands
mkdir -p "$TARGET_DIR/.claude/hooks" "$TARGET_DIR/.claude/commands"
cp -R "$TEMPLATE_DIR/.claude/hooks/." "$TARGET_DIR/.claude/hooks/"
cp -R "$TEMPLATE_DIR/.claude/commands/." "$TARGET_DIR/.claude/commands/"

# 3. Safely merge or install .claude/settings.json
if [[ ! -f "$TARGET_DIR/.claude/settings.json" ]]; then
  cp "$TEMPLATE_DIR/.claude/settings.json" "$TARGET_DIR/.claude/settings.json"
else
  cp "$TARGET_DIR/.claude/settings.json" "$TARGET_DIR/.claude/settings.json.pre-workflow.bak"
  python3 - "$TARGET_DIR/.claude/settings.json" "$TEMPLATE_DIR/.claude/settings.json" <<'PYEOF'
import json, sys
dst_path, src_path = sys.argv[1], sys.argv[2]
with open(dst_path, "r", encoding="utf-8") as f:
    dst = json.load(f)
with open(src_path, "r", encoding="utf-8") as f:
    src = json.load(f)
dst_hooks = dst.setdefault("hooks", {})
for event, entries in src.get("hooks", {}).items():
    existing = dst_hooks.setdefault(event, [])
    existing_json = {json.dumps(x, sort_keys=True) for x in existing}
    for entry in entries:
        if json.dumps(entry, sort_keys=True) not in existing_json:
            existing.append(entry)
with open(dst_path, "w", encoding="utf-8") as f:
    json.dump(dst, f, indent=2)
    f.write("\n")
PYEOF
  echo "  -> Merged hooks into existing .claude/settings.json (backup saved as .pre-workflow.bak)."
fi

# 4. Safely install or merge CLAUDE.md
if [[ ! -f "$TARGET_DIR/CLAUDE.md" ]]; then
  cp "$TEMPLATE_DIR/CLAUDE.md" "$TARGET_DIR/CLAUDE.md"
else
  if ! grep -q "Smart Staggered Workflow" "$TARGET_DIR/CLAUDE.md"; then
    cp "$TARGET_DIR/CLAUDE.md" "$TARGET_DIR/CLAUDE.md.pre-workflow.bak"
    {
      cat "$TEMPLATE_DIR/CLAUDE.md"
      echo ""
      echo "---"
      echo "## 7. Existing Project Rules (Preserved Automatically)"
      echo ""
      cat "$TARGET_DIR/CLAUDE.md.pre-workflow.bak"
    } > "$TARGET_DIR/CLAUDE.md"
    echo "  -> Merged workflow rules into existing CLAUDE.md (backup saved as CLAUDE.md.pre-workflow.bak)."
  else
    echo "  -> CLAUDE.md already includes Smart Staggered Workflow rules; left untouched."
  fi
fi

# 5. Research, References, Assets & AI_USAGE templates (never overwrite if already present)
mkdir -p \
  "$TARGET_DIR/docs/research/domain/sources" \
  "$TARGET_DIR/docs/research/references" \
  "$TARGET_DIR/docs/research/assets" \
  "$TARGET_DIR/docs/research/tech" \
  "$TARGET_DIR/docs/research/ux"
[[ -f "$TARGET_DIR/docs/research/INDEX.md" ]] || cp "$TEMPLATE_DIR/docs/research/INDEX.md" "$TARGET_DIR/docs/research/INDEX.md"
[[ -f "$TARGET_DIR/docs/research/references/README.md" ]] || cp "$TEMPLATE_DIR/docs/research/references/README.md" "$TARGET_DIR/docs/research/references/README.md"
[[ -f "$TARGET_DIR/docs/research/assets/README.md" ]] || cp "$TEMPLATE_DIR/docs/research/assets/README.md" "$TARGET_DIR/docs/research/assets/README.md"
[[ -f "$TARGET_DIR/AI_USAGE.md" ]] || cp "$TEMPLATE_DIR/AI_USAGE.md" "$TARGET_DIR/AI_USAGE.md"

# 6. Ensure executable permissions on all hooks & scripts
chmod +x "$TARGET_DIR/.claude/hooks/"*.sh "$TARGET_DIR/.workflow/stage-check.sh" "$TARGET_DIR/.workflow/scripts/"*.py

# 7. Append notifications log and local env file to .gitignore
touch "$TARGET_DIR/.gitignore"
for ignore_entry in ".workflow/notifications.log" ".env.vm"; do
  if ! grep -qxF "$ignore_entry" "$TARGET_DIR/.gitignore"; then
    echo "$ignore_entry" >> "$TARGET_DIR/.gitignore"
  fi
done

# 8. Initialize git if new repo and no .git yet
if [[ "$MODE" == "new" && ! -d "$TARGET_DIR/.git" ]]; then
  git -C "$TARGET_DIR" init -q
  echo "  -> Initialized new git repository."
fi

echo ""
echo "Done! Next steps:"
echo "  1. cd \"$TARGET_DIR\""
echo "  2. Launch Claude Code: claude"
echo "  3. Type /next to begin Stage 0 (Project Init & Linear Setup)."
