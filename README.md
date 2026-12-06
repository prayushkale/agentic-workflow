# Smart Staggered Agentic Workflow Kit

A reusable, mechanically enforced Claude Code workflow (kit v2.0) for building **new (greenfield)** or extending **existing (brownfield)** applications—locally on **macOS** or on a **fresh remote Linux VM**—without skipping UI/UX design, jumping prematurely into code, auto-deploying without confirmation, or exceeding **30–40% context**.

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

10. **Parallel Story Sessions (`/parallel`):** Stage 5 records each story's dependencies and the files it touches, groups them into **Waves**, and `/parallel` opens one Story Session per ready story: its own git worktree, branch, preview port and **herdr pane beside yours**. Stories merge one at a time through a merge lock (rebase → re-test → merge after CI).
11. **Overnight Autopilot (`/autopilot`):** lanes keep claiming the next ready story and build it end-to-end in fresh headless sessions, merge it after CI, and move on: no questions, decisions logged, stories needing a human are parked, morning report in `docs/autopilot/`.
12. **Always-visible status line:** `07 · ENG-12 · ▶ localhost:5174 · opus · ctx 23% · 5h 41% · wk 12% · $1.82` (stage, ticket, clickable preview, model, context, usage limits, cost). Usage per stage is logged in `AI_USAGE.md`.
13. **Review Checkpoints & screenshots:** after 4a, 4b and every UI story you get what was built, how to open it, what was auto-verified and a human-taste checklist, with desktop + mobile screenshots.
14. **Beginner-proof Human Action Cards** (`.workflow/guides/`): every manual step (Cloudflare/Vercel tokens, GitHub settings, Modal, Agent 37, Linear, notifications, herdr) with what, why, exact clicks, a check, and what to send back.
15. **Living logs:** `docs/ASSUMPTIONS.md` (assumptions, limitations, autopilot decisions) and `.workflow/friction.log` → `/workflow-retro` proposes improvements to this kit.
16. **Safe git by construction:** private GitHub repo from Stage 0; nothing is ever committed on local `main` after Story 0 (the cause of PR conflicts in v1).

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

## 2. Install Into a Project, and Upgrade Projects Later

```bash
~/agentic-workflow/install.sh /path/to/my-new-app --new        # brand-new project
~/agentic-workflow/install.sh /path/to/existing-repo --existing # existing codebase (keeps your CLAUDE.md & settings)
~/agentic-workflow/install.sh /path/to/any-installed-project --upgrade   # bring it to this kit version
```

**Upgrading after you improve this kit:** pull/commit the kit, then run `install.sh <project> --upgrade` (or just `install.sh <project>`, which detects an existing install). It replaces kit-owned files (commands, hooks, stages, scripts, guides), removes kit files a newer version dropped, adds new fields to `.workflow/state.json` without touching your progress, swaps only the `WORKFLOW-KIT` block of `CLAUDE.md` (your §8 commands and own rules stay), merges hooks into `.claude/settings.json` without duplicates, and stamps `.workflow/VERSION`. Backups are saved as `*.pre-upgrade.bak`. The session banner tells you when a project is behind the kit. Commit the result (from Stage 6 on: `.workflow/scripts/commit-state.sh "chore(workflow): kit <version>"`).

Then start Claude Code in the project, ideally inside **herdr** so Story Sessions and autopilot lanes open as panes beside you:
```bash
cd /path/to/my-new-app
herdr            # then, in the pane:
claude
```

Self-test of the kit itself: `tests/run.sh`.

---

## 3. Commands

| Command | What It Does |
| --- | --- |
| **`/next`** | Runs **only** the current stage (or, inside a Story Session, that story's stage). In the main session during the Story Loop it shows the story board. |
| **`/advance`** | Verifies the stage, checks Review Checkpoint + assumptions gates, commits on the right branch, updates Linear, logs usage/friction, unlocks the next stage. |
| **`/status`** | Progress, story board (waves, running, parked, ports), autopilot state, open assumptions, kit version, exact next command. |
| **`/feature "<idea>"`** | Feature Request mid-build: spec → impact check (UI → `/revisit 04a`) → new Linear stories with dependencies → re-planned waves. |
| **`/parallel [N]`** | Opens a Story Session (worktree + branch + preview port + herdr pane) for every story that can be built now. |
| **`/autopilot on\|off\|status\|report`** | Overnight mode: lanes build, verify, self-review, merge and move on; parks what needs a human; morning report. You start lanes with `! .workflow/scripts/autopilot-start.sh --until 07:00`. |
| **`/revisit <stage> "<reason>"`** / **`/resume`** | Rewind to refine an earlier stage (e.g. UI), then return. |
| **`/bug <issue>`** | Linear Bug → `fix/` worktree → root cause → failing test → minimal fix → PR → merge. |
| **`/offload [agent37\|modal\|auto] <task>`** | Heavy CPU/VM/Docker/Android → Agent 37; GPU/Blender/ML/batch → Modal; with cleanup. |
| **`/workflow-retro`** | Self-review of the workflow kit: what broke, stalled or prompted, and concrete kit fixes to bring back here. |

Helper scripts (also usable by hand): `.workflow/scripts/story.sh` (`start | stage | park | merge | cleanup | list`), `ready.sh`, `parallel.sh`, `commit-state.sh`, `check-env.sh` (prints only set / not set).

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
| **5** | `05-stories-and-linear.md` | `sonnet` / medium | `docs_only` | `tasks.md`, `.workflow/backlog.json` (deps, touches, **waves**) + Linear stories with blocked-by |
| **6** | `06-story-0-foundation.md` | `sonnet` / medium | `code_locked_to_ticket` | Story 0 (own worktree): scaffold, **manual-approval CI/CD**, `main` ruleset + auto-merge |
| **7** | `07-implement-story.md` | `sonnet` / medium | `code_locked_to_ticket` | **Parallel Story Sessions** (worktree + preview port): RED -> GREEN |
| **8** | `08-verify-and-browser.md` | `sonnet` / medium | `code_locked_to_ticket` | Tests + browser audit + screenshots + **Review Checkpoint** |
| **9** | `09-review-and-security.md` | `opus` / high | `code_locked_to_ticket` | `/speckit-converge`, `pr-review-toolkit`, `trailofbits` |
| **10–13** | `10-commit-pr-merge.md` | `haiku` / low | `code_locked_to_ticket` | Commits -> PR -> review -> **merge lock** -> squash merge -> Linear Done |
| **14** | `14-release.md` | `sonnet` / high | `release` | Playwright E2E, security audit, **manual-confirm deploy** |

---

## 5. Notifications, Sounds & Audio Summaries (Mac + Remote VM)

- **Local Mac:** a loud chime (`Sosumi`, played twice) the moment Claude needs permission or input, a soft chime (`Glass`) when it finishes, then a short spoken summary. Story Sessions say their ticket ("ENG-12 needs your permission…"). Banners need Script Editor notification permission: `.workflow/guides/macos-notifications.md`.
- **Tune:** `WORKFLOW_AUDIO=0` (silence), `WORKFLOW_SPEECH=0` (chimes only), `WORKFLOW_SOUND_ATTENTION`, `WORKFLOW_SOUND_DONE` (any name in `/System/Library/Sounds`), `WORKFLOW_SOUND_VOLUME` (default 2), `WORKFLOW_AUDIO_VOICE`, `WORKFLOW_AUDIO_RATE`.
- **Natural voice (optional, once per Mac):** `.workflow/scripts/tts-setup.sh` installs [Kitten TTS](https://github.com/KittenML/KittenTTS), a small open-source model that runs offline on the CPU (about 370 MB with the model, no torch). Each line renders in about 1.5 s while the chime plays. `tts-setup.sh --voices` plays all 8 voices; pick one with `WORKFLOW_TTS_VOICE` (default `Jasper`), adjust `WORKFLOW_TTS_SPEED`, or go back with `WORKFLOW_TTS=say` / `tts-setup.sh --remove`. Without it, or if it fails, the hook uses macOS `say`.
- **Autopilot:** silent; phone push via `WORKFLOW_NTFY_TOPIC` only when a story is parked or the night is over.
- **Remote Linux VM (over SSH):** `WORKFLOW_NTFY_TOPIC` ([ntfy.sh](https://ntfy.sh)) and/or `WORKFLOW_WEBHOOK_URL` (Discord/Slack) in `~/.env.vm`.
- v1 note: the spoken summary never played on macOS because of a bash 3.2 bug (empty array under `set -u`); fixed in 2.0.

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
