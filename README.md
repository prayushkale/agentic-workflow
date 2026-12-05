# Smart Staggered Agentic Workflow Kit

A reusable, mechanically enforced Claude Code workflow for building **new (greenfield)** or extending **existing (brownfield)** applications—locally on **macOS** or on a **fresh remote Linux VM**—without skipping UI/UX design, jumping prematurely into code, auto-deploying without confirmation, or exceeding **30–40% context**.

---

## Key Capabilities

1. **Mechanical Stage-Gate Hook (`.claude/hooks/stage-gate.sh`):** Physically blocks writing app code (`src/`, `package.json`, `npm install`, etc.) during Stages 0–5, blocks coding directly on `main` during Stages 6–13, and blocks production deploys until Stage 14 + explicit confirmation.
2. **UI/UX Split Into 4a (OpenDesign) -> Human Review -> 4b (Stitch & Assets):**
   - Always posts **clickable live OpenDesign & Stitch URLs** immediately so you can watch designs being created.
   - Hard-stops after OpenDesign so you can inspect, give feedback, and iterate before Stitch ever runs.
   - Enforces **Claude Code MCP orchestration + Gemini 4 Neon (High Effort)** in Stitch (never defaulting to Gemini 3.8 Flash).
3. **Generative Assets (`fal.ai` MCP) & Best-Current-Tool Discovery:**
   - Wired for **`fal.ai` MCP** (2D images, illustrations, textures, videos, audio, AI 3D).
   - Enforces researching the **latest fast, agent-native tools** before building (e.g., comparing [`wrong-nebula/forma`](https://github.com/wrong-nebula/forma) (`forma-mcp`, ~1.5 MB Rust 3D engine) vs `fal.ai` 3D vs legacy Blender, and asking for your confirmation).
4. **Visual & Product References (`docs/research/references/`):** Drop screenshots, mockups, or videos of apps you like; Claude also curates similar product references and feeds them into Stage 4a/4b.
5. **Continuous Feedback & Developer-Style Rewind (`/revisit` + `/resume`):** Iterate freely inside any stage, or jump back from implementation to refine UI/UX/Spec (`/revisit 04a-ui-ux-opendesign "Add filter drawer"`) and jump right back (`/resume`).
6. **Linear-First SDLC Flow:** Creates all Phase 1 work items in Linear **before** research starts and keeps tickets updated at start, checkpoints (with live links), PR review, revisits, and completion.
7. **Manual-Approval GitHub Actions CI/CD:** Auto-runs lint/typecheck/tests on every push/PR, while Cloudflare & Vercel production deploys require **manual `workflow_dispatch` + GitHub Environment approval** (never auto-deploys on push).
8. **Fresh-VM Auto-Bootstrap (`bootstrap-vm.sh`):** Push this repo to GitHub; on any fresh VM with only Claude Code installed, run one command to audit and install every missing CLI, MCP server, and Agent Skill.
9. **Automatic Remote Compute Offload (`Agent 37` CPU/VM + `Modal` GPU/Batch):** Automatically detects heavy compute requests or repo signals (Blender Cycles / 3D rendering, CUDA/ML/video/parallel batch -> **Modal**; Docker/Compose, full Linux VM, Android 14 emulator, XFCE desktop, heavy builds -> **Agent 37**), handles file transfer + live signed URLs + guaranteed ephemeral cleanup via `/offload` and `.workflow/scripts/`.

---

## 1. Save to GitHub & Bootstrap Any Fresh VM (1 Command)

Push this folder (`/Users/prayushkale/projects/agentic-workflow`) to your own GitHub repo (private or public). Then on **any fresh VM** (with only Claude Code installed):

```bash
git clone https://github.com/<your-username>/agentic-workflow.git ~/agentic-workflow
cp ~/agentic-workflow/.env.vm.example ~/.env.vm   # optional: add FAL_KEY, WORKFLOW_NTFY_TOPIC, etc.
~/agentic-workflow/bootstrap-vm.sh --install --env-file ~/.env.vm
```

*Tip: Run `./bootstrap-vm.sh --check` anytime to see `[OK]` vs `[MISSING]` without installing anything. Pass `--with-3d` on 3D projects (`threejs-skills` + `forma`) and `--with-compute` to install Agent 37 + Modal offload helpers/skills.*

### Quick Manual `fal.ai` MCP Setup (If Setting Up Standalone)
- **Local Mac (OAuth browser sign-in):**
  ```bash
  claude mcp add --transport http fal-ai https://mcp.fal.ai/mcp-relay
  ```
  *(Or run fal's official one-liner: `curl -fsSL https://fal.ai/mcp/install.sh | bash`)*
- **Headless Linux VM (API key — no browser needed):**
  ```bash
  export FAL_KEY="your-fal-api-key"
  claude mcp add --transport http fal-ai https://mcp.fal.ai/mcp --header "Authorization: Bearer $FAL_KEY"
  ```
- Verify inside Claude Code with `/mcp`.

---

## 2. Install Into Any New or Existing Project

```bash
# Brand-new project
~/agentic-workflow/install.sh /path/to/my-new-app --new

# Existing codebase (preserves your existing CLAUDE.md & .claude/settings.json)
~/agentic-workflow/install.sh /path/to/existing-repo --existing
```

Then start Claude Code in your project:
```bash
cd /path/to/my-new-app
claude
```

---

## 3. The 7 Commands You Need

| Command | What It Does |
| --- | --- |
| **`/next`** | Loads **only** the current stage from `.workflow/state.json` (< 35% context), works interactively, and stops for your feedback. |
| **`/advance`** | Verifies required files, commits the stage, updates Linear to Done, unlocks the next stage, and reminds you to `/clear`. |
| **`/offload [agent37\|modal\|auto] <task>`** | Offloads heavy CPU/VM/Docker/Android jobs to **Agent 37** or GPU/Blender/ML/batch jobs to **Modal** with file round-trip & automatic cleanup. |
| **`/revisit <stage> "<reason>"`** | Rewinds safely to an earlier stage (e.g., `/revisit 04a-ui-ux-opendesign "Add filter drawer"`), re-locks code edits, and saves your return point. |
| **`/resume`** | Commits your `/revisit` refinements, updates Linear (and stories if needed), and returns cleanly to where you left off. |
| **`/status`** | Displays progress checklist, safety lock, compute offload profile, Linear tickets, revisit stack, and recommended model. |
| **`/bug <issue>`** | Post-build bug loop: Linear Bug -> `fix/` branch -> root cause -> failing RED test -> minimal GREEN fix -> Chrome check -> PR. |

---

## 4. Stage Map, Models & Safety Locks

| Stage | Playbook | Model / Effort | Safety Lock | Primary Output |
| --- | --- | --- | --- | --- |
| **0** | `00-init.md` | `sonnet` / medium | `docs_only` | Env check, **Linear Stages 1–5 tickets created FIRST**, baseline |
| **0b** *(existing only)* | `00b-brownfield-audit.md` | `sonnet` / medium | `docs_only` | `docs/research/CODEBASE_MAP.md` |
| **1a** | `01a-domain-research.md` | `sonnet` / medium | `docs_only` | `SOURCES.md`, `DOMAIN_PRIMER.md`, `references/REFERENCES.md` |
| **1b** | `01b-grill-and-spec.md` | `opus` / high | `docs_only` | `constitution.md`, technology-agnostic `spec.md` |
| **2** | `02-tech-research.md` | `opus` / high | `docs_only` | `TECH_RESEARCH.md` + **Best-Current-Tool Discovery** verdict |
| **3** | `03-architecture.md` | `opus` / high | `docs_only` | `plan.md`, `docs/adr/001-*.md` |
| **4a** | `04a-ui-ux-opendesign.md` | `opus` / high | `docs_only` | **Live OpenDesign URL** + `DESIGN.md` (iterative review; NO Stitch!) |
| **4b** | `04b-ui-ux-stitch-and-assets.md` | `opus` / high | `docs_only` | **Live Stitch URL** (Gemini 4 Neon High) + `fal.ai`/`forma` assets |
| **5** | `05-stories-and-linear.md` | `sonnet` / medium | `docs_only` | `tasks.md` + Linear Backlog stories |
| **6** | `06-story-0-foundation.md` | `sonnet` / medium | `code_locked_to_ticket` | Story 0 PR: scaffold, **manual-approval CI/CD**, `CLAUDE.md` cmds |
| **7** | `07-implement-story.md` | `sonnet` / medium | `code_locked_to_ticket` | Worktree -> RED TDD tests -> GREEN minimal code |
| **8** | `08-verify-and-browser.md` | `sonnet` / medium | `code_locked_to_ticket` | Full test/build output + `claude --chrome` audit |
| **9** | `09-review-and-security.md` | `opus` / high | `code_locked_to_ticket` | `/speckit-converge`, `pr-review-toolkit`, `trailofbits` |
| **10–13** | `10-commit-pr-merge.md` | `haiku` / low | `code_locked_to_ticket` | Atomic commits -> PR -> review -> squash merge -> Linear Done |
| **14** | `14-release.md` | `sonnet` / high | `release` | Playwright E2E, security audit, **manual-confirm deploy** |

---

## 5. Notifications & Audio Summaries (Mac + Remote VM)

- **Local Mac:** Automatically displays a macOS banner + speaks a short audio summary via `say` (set `WORKFLOW_AUDIO=0` to mute).
- **Remote Linux VM (over SSH):** Set `WORKFLOW_NTFY_TOPIC` (free push alerts via [ntfy.sh](https://ntfy.sh)) and/or `WORKFLOW_WEBHOOK_URL` (Discord/Slack) in `~/.env.vm` or `~/.bashrc`.

---

## 6. Remote Compute Offload Setup & Smoke Tests (Agent 37 + Modal)

- **Agent 37 (CPU / Full Linux VM / Docker / Android 14):**
  ```bash
  export AGENT37_API_KEY="sk_live_..."   # from https://www.agent37.com/dashboard/cloud/api-keys
  python3 template/.workflow/scripts/agent37-run.py --smoke-test
  ```
- **Modal (Serverless NVIDIA GPUs / Blender Cycles / Parallel Batch):**
  ```bash
  uvx modal setup                         # local Mac browser auth (or export MODAL_TOKEN_ID & MODAL_TOKEN_SECRET on VMs)
  uv run --with modal template/.workflow/scripts/modal-run.py --smoke-test --gpu T4
  ```
- Both smoke tests verify full round-trip execution: **create instance/sandbox -> upload input -> execute compute (+ GPU check on Modal) -> download & verify returned artifact -> delete/terminate cleanly so billing stops immediately.**
