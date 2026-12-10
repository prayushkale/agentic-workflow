#!/usr/bin/env bash
# One-line installer for the Agentic Workflow Kit.
#
#   curl -fsSL https://raw.githubusercontent.com/prayushkale/agentic-workflow/main/get.sh | bash
#   curl -fsSL .../get.sh | bash -s -- ~/code/my-app --new        # fetch kit + install into a project
#   curl -fsSL .../get.sh | bash -s -- ~/code/my-repo --existing  # existing codebase
#   curl -fsSL .../get.sh | bash -s -- --bootstrap                # fetch kit + audit tools (no installs)
#
# Re-running updates the kit (git pull --ff-only). Then upgrade a project with:
#   ~/.agentic-workflow/install.sh <project> --upgrade
#
# Options:
#   --ref <branch|tag>   check out a specific kit version (default: the repo's default branch)
#   --bootstrap          run bootstrap-vm.sh --check after fetching (audit CLIs, MCP servers, skills)
#   <project> [--new|--existing|--upgrade]   passed straight to install.sh
#
# Environment:
#   AGENTIC_WORKFLOW_HOME   where the kit lives (default: ~/.agentic-workflow)
#   AGENTIC_WORKFLOW_REPO   git URL to clone (default: the public GitHub repo)

set -euo pipefail

KIT_HOME="${AGENTIC_WORKFLOW_HOME:-$HOME/.agentic-workflow}"
REPO="${AGENTIC_WORKFLOW_REPO:-https://github.com/prayushkale/agentic-workflow.git}"
REF=""
BOOTSTRAP=0
INSTALL_ARGS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --ref) REF="${2:?--ref needs a branch or tag}"; shift 2 ;;
    --bootstrap) BOOTSTRAP=1; shift ;;
    -h|--help) sed -n 2,20p "$0" 2>/dev/null || echo "See https://github.com/prayushkale/agentic-workflow#quick-start"; exit 0 ;;
    *) INSTALL_ARGS+=("$1"); shift ;;
  esac
done

say() { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

missing=()
for c in git python3 bash; do command -v "$c" >/dev/null 2>&1 || missing+=("$c"); done
if [[ ${#missing[@]} -gt 0 ]]; then
  die "missing required tools: ${missing[*]}. Install them (macOS: xcode-select --install; Debian/Ubuntu: sudo apt install git python3) and re-run."
fi

if [[ -d "$KIT_HOME/.git" ]]; then
  say "Updating kit in $KIT_HOME"
  git -C "$KIT_HOME" fetch -q --tags origin
  [[ -n "$REF" ]] && git -C "$KIT_HOME" checkout -q "$REF"
  if git -C "$KIT_HOME" symbolic-ref -q HEAD >/dev/null; then
    git -C "$KIT_HOME" pull -q --ff-only || die "local changes in $KIT_HOME block the update; commit or stash them."
  fi
elif [[ -e "$KIT_HOME" ]]; then
  die "$KIT_HOME exists but is not a git checkout. Move it away or set AGENTIC_WORKFLOW_HOME."
else
  say "Cloning kit into $KIT_HOME"
  git clone -q "$REPO" "$KIT_HOME"
  [[ -n "$REF" ]] && git -C "$KIT_HOME" checkout -q "$REF"
fi
say "Kit version $(cat "$KIT_HOME/VERSION")"

if [[ $BOOTSTRAP -eq 1 ]]; then
  say "Auditing tools (no installs). Use $KIT_HOME/bootstrap-vm.sh --install to fill gaps."
  "$KIT_HOME/bootstrap-vm.sh" --check || true
fi

if [[ ${#INSTALL_ARGS[@]} -gt 0 ]]; then
  say "Installing into ${INSTALL_ARGS[0]}"
  "$KIT_HOME/install.sh" "${INSTALL_ARGS[@]}"
else
  cat <<EOF

Next steps:
  1. Install into a project:   $KIT_HOME/install.sh ~/code/my-app --new        (or --existing)
  2. Start Claude Code there:  cd ~/code/my-app && claude
  3. Run the first stage:      /next

Optional: audit your tools with  $KIT_HOME/bootstrap-vm.sh --check
EOF
fi
