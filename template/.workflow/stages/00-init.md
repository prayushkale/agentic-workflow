# Stage 0: Project Initialization, Environment Check & Linear-First SDLC Setup

- **Model / Effort:** `sonnet` / `medium`
- **Safety Lock:** `docs_only` (app code locked)
- **Context Target:** < 25%
- **Use:** `Linear MCP`, `git`
- **Keep Out:** Scaffolding tools, package installers, `obra/superpowers`, `OpenDesign`, `Stitch`

## Steps

1. **Quick Environment / Skills Check (Especially on Fresh VMs):**
   - Run `claude mcp list` (or check required tools) to confirm `linear-server`, `context7`, `fal-ai`, `opendesign`, `google-stitch`, and `treg` are available.
   - If the project may need remote CPU/VM or GPU offload, note whether **Agent 37** (`AGENT37_API_KEY`) and **Modal** (`~/.modal.toml` / `MODAL_TOKEN_ID`) are configured (run `--check` only if relevant).
   - If any are missing, inform the user in plain English and tell them they can run `~/agentic-workflow/bootstrap-vm.sh --install` (with `--with-compute` for Agent 37 + Modal helpers) to auto-install everything.
2. **Detect Project Mode & Ask Setup Questions (Beginner-Friendly):**
   - Inspect the repo root (`ls -la`, `git status`).
   - Ask the user 4 concise questions (briefly explaining any technical terms):
     1. **Project name & 1–2 sentence goal** (or confirm `task.txt` if present).
     2. **New (greenfield)** project or **existing (brownfield)** codebase?
     3. **Linear team & project name** where we will create ALL SDLC work items first.
     4. **Preferred hosting target** (Cloudflare, Vercel, or decide in Stage 2), whether the project needs **heavy remote CPU/VM (Agent 37)** or **GPU/batch compute (Modal — e.g. Blender/3D rendering, ML, video)**, and whether you already have **UI/product screenshots or inspiration links** to drop into `docs/research/references/`.
3. **Create ALL Phase 1 SDLC Work Items in Linear FIRST (Before Any Research Starts!):**
   - Using `Linear MCP`, create a Milestone/Epic called **"Phase 1: Discovery, Architecture & UI/UX"** and create 7 ordered work items:
     1. `Stage 1a: Domain Grounding, Primary Sources & Visual References`
     2. `Stage 1b: Requirements Grilling, Constitution & Spec`
     3. `Stage 2: Technical Research, Best-Current-Tool Discovery & Verdict`
     4. `Stage 3: Architecture Plan & ADRs`
     5. `Stage 4a: UI/UX OpenDesign System & DESIGN.md`
     6. `Stage 4b: UI/UX Stitch Screen Mocks & Generated Assets`
     7. `Stage 5: Story Breakdown, Audit & Linear Backlog Sync`
   - Record every Linear issue ID into `.workflow/state.json -> stage_tickets` and print the clickable **Linear Project URL** so the user can track all SDLC progress live.
4. **Finalize Clean Baseline:**
   - Update `.workflow/state.json` (`project_name`, `project_mode`, `linear_project`, `deploy_target`, and `compute_profile` if heavy VM/GPU compute is expected).
   - Confirm `CLAUDE.md`, `docs/research/INDEX.md`, `docs/research/references/README.md`, and `AI_USAGE.md` exist.

## Exit Gate (HARD STOP)
- Do NOT begin domain research or design yet.
- Print the Linear Project URL + table of all 7 created Stage 1–5 Linear ticket IDs.
- Tell the user: *"If you have any UI screenshots or reference links, drop them into `docs/research/references/` now! When ready, run `/advance`, `/clear`, and `/next`."*
