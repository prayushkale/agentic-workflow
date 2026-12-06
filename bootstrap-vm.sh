#!/usr/bin/env bash
# Fresh-VM & Local Environment Auto-Auditor + Full Installer
# Checks every CLI, MCP server, and Agent Skill required by the Smart Staggered Workflow,
# and installs any missing pieces automatically.
#
# Usage:
#   ./bootstrap-vm.sh --check                         # Audit only (no installs)
#   ./bootstrap-vm.sh --install                       # Audit & auto-install everything missing
#   ./bootstrap-vm.sh --install --with-3d             # Also install 3D skills & forma guidance
#   ./bootstrap-vm.sh --install --env-file ~/.env.vm  # Load API keys (FAL_KEY, etc.) first

set -euo pipefail

MODE="check"
WITH_3D=0
WITH_COMPUTE=0
ENV_FILE=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --check)
      MODE="check"
      shift
      ;;
    --install)
      MODE="install"
      shift
      ;;
    --with-3d)
      WITH_3D=1
      shift
      ;;
    --with-compute)
      WITH_COMPUTE=1
      shift
      ;;
    --env-file)
      ENV_FILE="${2:-}"
      shift 2
      ;;
    -h|--help)
      cat <<'EOF'
Usage: ./bootstrap-vm.sh [--check | --install] [--with-3d] [--with-compute] [--env-file PATH]

  --check            Audit CLIs, MCP servers, and Agent Skills (read-only)
  --install          Auto-install all missing CLIs, MCP servers, and Agent Skills
  --with-3d          Also check/install 3D tooling (threejs-skills + wrong-nebula/forma)
  --with-compute     Also check/install remote compute offload tooling (Agent 37 + Modal CLI/MCP/skills)
  --env-file PATH    Source environment variables (FAL_KEY, AGENT37_API_KEY, MODAL_TOKEN_*, etc.) before setup
EOF
      exit 0
      ;;
    *)
      echo "ERROR: Unknown option '$1'" >&2
      exit 1
      ;;
  esac
done

if [[ -n "$ENV_FILE" ]]; then
  if [[ -f "$ENV_FILE" ]]; then
    set -a
    # shellcheck disable=SC1090
    source "$ENV_FILE"
    set +a
    echo "Loaded environment variables from: $ENV_FILE"
  else
    echo "WARNING: Env file not found: $ENV_FILE" >&2
  fi
fi

OS_NAME="$(uname -s)"
IS_SSH="${SSH_CONNECTION:-}"
ENV_TYPE="Local macOS"
[[ "$OS_NAME" == "Linux" || -n "$IS_SSH" ]] && ENV_TYPE="Linux VM / Headless SSH"

echo "============================================================"
echo " Smart Agentic Workflow Bootstrapper ($MODE mode)"
echo " Environment: $ENV_TYPE"
echo "============================================================"

MISSING_COUNT=0
AUTH_NOTES=()

has_cmd() { command -v "$1" >/dev/null 2>&1; }

# ------------------------------------------------------------
# 1. Core CLI Tools
# ------------------------------------------------------------
echo ""
echo "[1/3] Checking Core CLIs..."
for bin in git gh node npx python3 claude treg specify playwright herdr gitleaks; do
  if has_cmd "$bin"; then
    printf "  [OK]      %s\n" "$bin"
  else
    printf "  [MISSING] %s\n" "$bin"
    MISSING_COUNT=$((MISSING_COUNT + 1))
    if [[ "$MODE" == "install" ]]; then
      case "$bin" in
        treg)
          echo "            -> Installing treg.to CLI..."
          curl -fsSL https://treg.to/install.sh | sh || echo "            ! treg install failed; retry manually"
          AUTH_NOTES+=("Run 'treg login' to authenticate treg.to")
          ;;
        specify)
          echo "            -> Installing GitHub Spec-Kit (specify-cli)..."
          if has_cmd uv; then
            uv tool install specify-cli --from git+https://github.com/github/spec-kit.git || true
          elif has_cmd pipx; then
            pipx install git+https://github.com/github/spec-kit.git || true
          elif has_cmd pip3; then
            pip3 install --user git+https://github.com/github/spec-kit.git || true
          else
            echo "            ! Install uv or pipx first, then run: uv tool install specify-cli --from git+https://github.com/github/spec-kit.git"
          fi
          ;;
        playwright)
          echo "            -> Installing Playwright CLI..."
          npm install -g playwright || true
          ;;
        herdr)
          echo "            -> Installing herdr (side-by-side panes for Story Sessions and autopilot lanes)..."
          if has_cmd brew; then brew install herdr || true; else curl -fsSL https://herdr.dev/install.sh | sh || true; fi
          ;;
        gitleaks)
          echo "            -> Installing gitleaks (secret scanning that never prints the secret)..."
          if has_cmd brew; then brew install gitleaks || true; else echo "            ! Install from https://github.com/gitleaks/gitleaks/releases"; fi
          ;;
        gh)
          echo "            ! Install GitHub CLI (https://cli.github.com) via apt/brew, then run: gh auth login"
          ;;
        *)
          echo "            ! Please install system tool '$bin' via apt/brew."
          ;;
      esac
    fi
  fi
done

if [[ "$WITH_3D" -eq 1 ]]; then
  if has_cmd forma; then
    printf "  [OK]      forma (wrong-nebula/forma 3D engine)\n"
  else
    printf "  [MISSING] forma (optional fast Rust 3D engine: https://github.com/wrong-nebula/forma)\n"
    if [[ "$MODE" == "install" && "$(has_cmd cargo && echo 1 || echo 0)" == "1" ]]; then
      echo "            -> Installing wrong-nebula/forma via cargo..."
      cargo install --git https://github.com/wrong-nebula/forma || echo "            ! Install forma from https://github.com/wrong-nebula/forma/releases"
    elif [[ "$MODE" == "install" ]]; then
      echo "            -> Download prebuilt forma binary from: https://github.com/wrong-nebula/forma/releases"
    fi
  fi
fi

if [[ "$WITH_COMPUTE" -eq 1 ]]; then
  if has_cmd modal; then
    printf "  [OK]      modal (Modal GPU/Sandbox CLI)\n"
  else
    printf "  [MISSING] modal (Modal GPU/Sandbox CLI)\n"
    MISSING_COUNT=$((MISSING_COUNT + 1))
    if [[ "$MODE" == "install" ]]; then
      if has_cmd uv; then
        echo "            -> Installing modal CLI via uv tool install..."
        uv tool install modal || true
      elif has_cmd pip3; then
        echo "            -> Installing modal via pip3..."
        pip3 install --user modal || true
      else
        echo "            ! Install uv or pip3 first, then run: uv tool install modal"
      fi
    fi
  fi

  if [[ -n "${AGENT37_API_KEY:-}" ]]; then
    printf "  [OK]      ENV: AGENT37_API_KEY is set\n"
  else
    printf "  [INFO]    ENV: AGENT37_API_KEY not set (set in ~/.env.vm for Agent 37 offload)\n"
    AUTH_NOTES+=("Set AGENT37_API_KEY from https://www.agent37.com/dashboard/cloud/api-keys")
  fi

  if [[ -f "$HOME/.modal.toml" || ( -n "${MODAL_TOKEN_ID:-}" && -n "${MODAL_TOKEN_SECRET:-}" ) ]]; then
    printf "  [OK]      AUTH: Modal credentials detected\n"
    if [[ "$MODE" == "install" && ! -f "$HOME/.modal.toml" && -n "${MODAL_TOKEN_ID:-}" && -n "${MODAL_TOKEN_SECRET:-}" ]] && has_cmd modal; then
      echo "            -> Writing Modal token config via modal token set..."
      modal token set --token-id "$MODAL_TOKEN_ID" --token-secret "$MODAL_TOKEN_SECRET" || true
    fi
  else
    printf "  [INFO]    AUTH: Modal not authenticated yet\n"
    AUTH_NOTES+=("Authenticate Modal via 'modal setup' (Mac) or export MODAL_TOKEN_ID & MODAL_TOKEN_SECRET (VM)")
  fi
fi

# ------------------------------------------------------------
# 2. Claude Code MCP Servers
# ------------------------------------------------------------
echo ""
echo "[2/3] Checking Claude Code MCP Servers..."
MCP_LIST=""
if has_cmd claude; then
  MCP_LIST="$(claude mcp list 2>/dev/null || true)"
else
  echo "  ! 'claude' CLI not found; skipping MCP inspection."
fi

check_or_install_mcp() {
  local name="$1"
  local install_cmd="$2"
  local auth_hint="$3"

  if echo "$MCP_LIST" | grep -qiE "(^|[[:space:]])${name}([[:space:]:]|$)"; then
    printf "  [OK]      MCP: %s\n" "$name"
  else
    printf "  [MISSING] MCP: %s\n" "$name"
    MISSING_COUNT=$((MISSING_COUNT + 1))
    if [[ "$MODE" == "install" && -n "$install_cmd" ]] && has_cmd claude; then
      echo "            -> Running: $install_cmd"
      eval "$install_cmd" || echo "            ! Failed adding MCP '$name'; verify manually."
      [[ -n "$auth_hint" ]] && AUTH_NOTES+=("$auth_hint")
    fi
  fi
}

check_or_install_mcp \
  "linear-server" \
  "claude mcp add --transport http linear-server https://mcp.linear.app/mcp" \
  "Run '/mcp' in Claude Code to authenticate Linear MCP"

check_or_install_mcp \
  "context7" \
  "claude mcp add --transport http context7 https://mcp.context7.com/mcp" \
  ""

# fal.ai MCP: prefer Bearer FAL_KEY on headless VMs, OAuth relay on local Mac!
if [[ -n "${FAL_KEY:-}" ]]; then
  check_or_install_mcp \
    "fal-ai" \
    "claude mcp add --transport http fal-ai https://mcp.fal.ai/mcp --header \"Authorization: Bearer \$FAL_KEY\"" \
    ""
else
  check_or_install_mcp \
    "fal-ai" \
    "claude mcp add --transport http fal-ai https://mcp.fal.ai/mcp-relay" \
    "Authenticate fal.ai MCP via '/mcp' (or export FAL_KEY on headless VMs)"
fi

check_or_install_mcp \
  "google-stitch" \
  "claude mcp add --transport http google-stitch https://stitch.googleapis.com/mcp" \
  "Authenticate Google Stitch MCP via '/mcp' (and select Gemini 4 Neon High Effort in Stitch UI!)"

if has_cmd od; then
  check_or_install_mcp \
    "opendesign" \
    "od mcp install claude" \
    "Verify OpenDesign MCP in '/mcp'"
elif [[ -n "${OPENDESIGN_API_KEY:-}" ]]; then
  check_or_install_mcp \
    "opendesign" \
    "claude mcp add --transport http opendesign https://api.open-design.ai/mcp --header \"Authorization: Bearer \$OPENDESIGN_API_KEY\"" \
    ""
else
  check_or_install_mcp \
    "opendesign" \
    "" \
    "Install OpenDesign CLI ('od mcp install claude') or set OPENDESIGN_API_KEY and re-run bootstrap"
fi

if [[ "$WITH_COMPUTE" -eq 1 ]]; then
  check_or_install_mcp \
    "agent37-docs" \
    "claude mcp add --transport http agent37-docs https://www.agent37.com/docs/mcp" \
    ""
fi

# ------------------------------------------------------------
# 3. Global Agent Skills (npx skills add -g)
# ------------------------------------------------------------
echo ""
echo "[3/3] Checking Global Agent Skills..."
SKILL_REPOS=(
  "mattpocock/skills"
  "obra/superpowers"
  "vercel-labs/agent-skills"
  "cloudflare/skills"
  "uditgoenka/autoresearch"
  "trailofbits/skills"
)
if [[ "$WITH_3D" -eq 1 ]]; then
  SKILL_REPOS+=("threejs-skills")
fi

SKILL_SEARCH_DIRS=("$HOME/.agents/skills" "$HOME/.claude/skills")
INSTALLED_SKILLS_TEXT=""
for d in "${SKILL_SEARCH_DIRS[@]}"; do
  if [[ -d "$d" ]]; then
    INSTALLED_SKILLS_TEXT+="$(ls -1 "$d" 2>/dev/null || true)"$'\n'
  fi
done

for repo in "${SKILL_REPOS[@]}"; do
  short_key="${repo##*/}"
  owner_key="${repo%%/*}"
  if echo "$INSTALLED_SKILLS_TEXT" | grep -qiE "(${short_key}|${owner_key}|grill|superpowers|vercel|cloudflare|autoresearch|trailofbits|threejs)" && [[ "$MODE" == "check" ]]; then
    # Specific check per repo marker
    case "$repo" in
      mattpocock/skills) marker="grill" ;;
      obra/superpowers) marker="superpowers|worktree|tdd|debugging" ;;
      vercel-labs/agent-skills) marker="vercel" ;;
      cloudflare/skills) marker="cloudflare" ;;
      uditgoenka/autoresearch) marker="autoresearch" ;;
      trailofbits/skills) marker="trailofbits|insecure-defaults|differential" ;;
      threejs-skills) marker="threejs" ;;
      *) marker="$short_key" ;;
    esac
    if echo "$INSTALLED_SKILLS_TEXT" | grep -qiE "$marker"; then
      printf "  [OK]      Skill pack: %s\n" "$repo"
      continue
    fi
  fi

  # Re-check accurately for both check & install
  case "$repo" in
    mattpocock/skills) marker="grill" ;;
    obra/superpowers) marker="superpowers|worktree|tdd|debugging" ;;
    vercel-labs/agent-skills) marker="vercel" ;;
    cloudflare/skills) marker="cloudflare" ;;
    uditgoenka/autoresearch) marker="autoresearch" ;;
    trailofbits/skills) marker="trailofbits|insecure-defaults|differential" ;;
    threejs-skills) marker="threejs" ;;
    *) marker="$short_key" ;;
  esac

  if echo "$INSTALLED_SKILLS_TEXT" | grep -qiE "$marker"; then
    printf "  [OK]      Skill pack: %s\n" "$repo"
  else
    printf "  [MISSING] Skill pack: %s\n" "$repo"
    MISSING_COUNT=$((MISSING_COUNT + 1))
    if [[ "$MODE" == "install" ]] && has_cmd npx; then
      echo "            -> Installing via: npx -y skills add $repo -g -y"
      npx -y skills add "$repo" -g -y || echo "            ! Could not auto-install '$repo'; install manually via 'npx skills add $repo -g'"
    fi
  fi
done

if [[ "$WITH_COMPUTE" -eq 1 ]]; then
  if echo "$INSTALLED_SKILLS_TEXT" | grep -qiE "agent37"; then
    printf "  [OK]      Skill pack: agent37 (https://www.agent37.com/docs)\n"
  else
    printf "  [MISSING] Skill pack: agent37 (https://www.agent37.com/docs)\n"
    MISSING_COUNT=$((MISSING_COUNT + 1))
    if [[ "$MODE" == "install" ]] && has_cmd npx; then
      echo "            -> Installing Agent 37 skill..."
      npx -y skills add https://www.agent37.com/docs -g -y || echo "            ! Install manually: npx skills add https://www.agent37.com/docs -g"
    fi
  fi

  if echo "$INSTALLED_SKILLS_TEXT" | grep -qiE "^modal$"; then
    printf "  [OK]      Skill pack: modal (official versioned skill)\n"
  else
    printf "  [MISSING] Skill pack: modal (official versioned skill)\n"
    MISSING_COUNT=$((MISSING_COUNT + 1))
    if [[ "$MODE" == "install" ]] && has_cmd modal; then
      echo "            -> Installing Modal official skill..."
      modal skills install --claude --global -y || true
    elif [[ "$MODE" == "install" ]] && has_cmd uvx; then
      echo "            -> Installing Modal official skill via uvx..."
      uvx modal skills install --claude --global -y || true
    fi
  fi
fi

# ------------------------------------------------------------
# Summary & Next Auth Steps
# ------------------------------------------------------------
echo ""
echo "============================================================"
if [[ "$MODE" == "check" ]]; then
  if [[ "$MISSING_COUNT" -eq 0 ]]; then
    echo " All workflow dependencies are installed!"
  else
    echo " Found $MISSING_COUNT missing item(s)."
    echo " Run './bootstrap-vm.sh --install' to install everything automatically."
  fi
else
  echo " Bootstrap install pass finished!"
  if [[ ${#AUTH_NOTES[@]} -gt 0 ]]; then
    echo ""
    echo " One-time login / auth reminders:"
    for note in "${AUTH_NOTES[@]}"; do
      echo "   - $note"
    done
  fi
  echo ""
  echo " Verify MCP connections anytime by running 'claude' and typing: /mcp"
fi
echo "============================================================"
