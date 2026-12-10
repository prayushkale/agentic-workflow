# Stage 0: Project Initialization, Environment Check & Linear-First SDLC Setup

- **Model / Effort:** `sonnet` / `medium`
- **Safety Lock:** `docs_only` (app code locked)
- **Context Target:** < 25%
- **Use:** `Linear MCP`, `git`
- **Keep Out:** Scaffolding tools, package installers, `obra/superpowers`, `OpenDesign`, `Stitch`

## Steps

1. **Quick Environment / Skills Check (Especially on Fresh VMs):**
   - Run `claude mcp list` (or check required tools) to confirm `linear-server`, `context7`, `fal-ai`, `opendesign`, `google-stitch`, and `treg` are available.
   - Run `.workflow/scripts/check-env.sh` to see which credentials are configured. It prints only "set / not set" and the matching guide. **Never** `echo`, `env | grep`, `cat` or otherwise print a key or `.env` file: it leaks the value into the transcript and safety hooks will (rightly) stop the command.
   - For anything missing that this project will need, show the Human Action Card from `.workflow/guides/` (don't just name the service or give a link).
   - If any are missing, inform the user in plain English and tell them they can run the kit's `bootstrap-vm.sh --install` (its folder is in `.workflow/kit-source.json`; default `~/.agentic-workflow`) (with `--with-compute` for Agent 37 + Modal helpers) to auto-install everything.
2. **Detect Project Mode & Ask Setup Questions (Beginner-Friendly):**
   - Inspect the repo root (`ls -la`, `git status`).
   - Ask the user 4 concise questions (briefly explaining any technical terms):
     1. **Project name & 1–2 sentence goal** (or confirm `task.txt` if present).
     2. **New (greenfield)** project or **existing (brownfield)** codebase?
     3. **Linear team & project name** where we will create ALL SDLC work items first.
     4. **Preferred hosting target** (Cloudflare, Vercel, or decide in Stage 2), whether the project needs **heavy remote CPU/VM (Agent 37)** or **GPU/batch compute (Modal — e.g. Blender/3D rendering, ML, video)**, and whether you already have **UI/product screenshots or inspiration links** to drop into `docs/research/references/`.
3. **Private GitHub Repository from Day One:**
   - If `git remote get-url origin` already works, keep it and record the URL.
   - Otherwise explain in one line why (backup, PRs, CI, and the merge rules autopilot relies on), confirm the repo name and owner (default: the folder name under the user's own account), then:
     1. `git init` if needed; scan before the first commit: `gitleaks dir --redact .` (if installed) and make sure `.env*` files are gitignored.
     2. `git add -A && git commit -m "chore: initial commit"` (allowed: the repo is not protected yet).
     3. `gh repo create <name> --private --source=. --remote=origin --push`
   - If `gh` isn't logged in, give the Human Action Card: run `! gh auth login`, choose GitHub.com → HTTPS → "Login with a web browser".
   - Print the clickable repo URL.
4. **Create ALL Phase 1 SDLC Work Items in Linear FIRST (Before Any Research Starts!):**
   - Using `Linear MCP`, create a Milestone/Epic called **"Phase 1: Discovery, Architecture & UI/UX"** and create 7 ordered work items:
     1. `Stage 1a: Domain Grounding, Primary Sources & Visual References`
     2. `Stage 1b: Requirements Grilling, Constitution & Spec`
     3. `Stage 2: Technical Research, Best-Current-Tool Discovery & Verdict`
     4. `Stage 3: Architecture Plan & ADRs`
     5. `Stage 4a: UI/UX OpenDesign System & DESIGN.md`
     6. `Stage 4b: UI/UX Stitch Screen Mocks & Generated Assets`
     7. `Stage 5: Story Breakdown, Audit & Linear Backlog Sync`
   - Assign every item to the user (`assignee: "me"`). Create the labels `agent: claude`, `human` and `needs-human` in the team if missing (Stories Claude builds get `agent: claude`; steps only the user can do get `human`).
   - Record every Linear issue ID into `.workflow/state.json -> stage_tickets` and print the clickable **Linear Project URL** so the user can track all SDLC progress live.
5. **Finalize Clean Baseline:**
   - Update `.workflow/state.json` (`project_name`, `project_mode`, `linear_project`, `deploy_target`, and `compute_profile` if heavy VM/GPU compute is expected).
   - Confirm `CLAUDE.md`, `docs/research/INDEX.md`, `docs/research/references/README.md`, `docs/ASSUMPTIONS.md` and `AI_USAGE.md` exist.
   - Log the setup answers that were guesses (e.g. hosting target "decide later") in `docs/ASSUMPTIONS.md`.

## Exit Gate (HARD STOP)
- Do NOT begin domain research or design yet.
- Print the GitHub repo URL, the Linear Project URL + table of all 7 created Stage 1–5 Linear ticket IDs.
- Tell the user: *"If you have any UI screenshots or reference links, drop them into `docs/research/references/` now! When ready, run `/advance`, `/clear`, and `/next`."*
