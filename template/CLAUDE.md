<!-- WORKFLOW-KIT:BEGIN (managed by install.sh --upgrade; edit project rules in section 8 below, not here) -->
# Project Rules & Smart Workflow Guide (`CLAUDE.md`)

> Detailed stage instructions live in `.workflow/stages/` and are loaded ONE stage at a time via `/next` to keep context under 30–40%. Vocabulary: Stage, Story, Wave, Story Session, Feature Request, Bug, Revisit, Review Checkpoint, Human Action Card, Assumption, Friction, Autopilot.

## 1. Communication: Assume the User Knows Nothing
- Explain every technical term in one plain-English sentence (what it is, why it matters). Ask in small batches (3–5 questions) and wait for feedback before finalizing.
- **Human Action Card (mandatory)** for anything only the human can do (create a token, log in, click a setting). Never just name it or drop a link. Use: **What** / **Why the project needs it** / **Steps** (numbered, exact URLs and button labels) / **Check it worked** / **Send back** (never paste secrets into chat). Reuse `.workflow/guides/*.md` when one exists; write a new card in the same format when not.

## 2. Staggered Workflow, State & Git Rules
- `.workflow/state.json` = phase-level state (current stage, safety lock, stage tickets, revisit stack). During the Story Loop each Story's progress lives in `.workflow/stories/<TICKET>.json` on its own branch, and the active ticket comes from the branch name (`feat|fix|chore/<ticket>-<slug>`).
- **Never skip stages.** "Looks good" does not advance anything: only `/advance` (or `/revisit` + `/resume`) moves stages.
- **Never commit on local `main` once Story 0 starts.** Story work is committed on the story branch inside its worktree (`.workflow/scripts/story.sh start <TICKET>`). Workflow/doc changes made on main go through `.workflow/scripts/commit-state.sh "<msg>" <paths>` (pushes immediately in Stages 0–5; short-lived PR + auto-merge afterwards). Never force-push main.
- **Progressive disclosure:** read only the active stage file; delegate heavy scans/reviews to subagents; suggest `/clear` after `/advance`.
- **Hooks are law:** `.claude/hooks/stage-gate.sh` blocks code in Stages 0–5, edits on main, commits on main, prod deploys, and risky autopilot actions. Never work around a hook.
- **Credentials:** check them only with `.workflow/scripts/check-env.sh` (prints set / not set). Never `echo`, `cat`, `grep` or print a key, `.env` file or token. Leak scans use `gitleaks git --pre-commit --redact --staged` (or `gitleaks dir --redact`).

## 3. Visibility: Live Links, Preview, Review Checkpoints, Screenshots
- **Live links always:** the moment you open OpenDesign, Stitch, a PR, Linear or a preview, print the clickable URL. Put the current design/preview URL in `.workflow/preview.json` (`{"label": "...", "url": "..."}`) so the status line shows it.
- **Preview:** each Story Session runs its dev server on its own port (`port` in its story file; `.workflow/scripts/story.sh list` shows all). Start it in the background and print `http://localhost:<port>`.
- **Review Checkpoint** after Stages 4a, 4b and every Story with UI (end of Stage 8): write `docs/reviews/<stage-or-TICKET>.md` from `.workflow/templates/review-checkpoint.md` (what was built, how to open it, what was auto-verified, the human-taste checklist, screenshots, open Assumptions) and present it. `/advance` refuses until it says `Approved: yes`. Autopilot self-approves and lists it in the morning report.
- **Screenshots:** desktop 1440px + mobile 375px into `docs/screenshots/<stage-or-TICKET>/`, referenced from the Review Checkpoint, PR and Linear.

## 4. Assumptions, Limitations & Friction
- Every assumption you make and every limitation you discover goes in `docs/ASSUMPTIONS.md` as a table row (date, stage/ticket, type `assumption|limitation|autopilot-decision`, statement, status `open|confirmed|wrong`, link) the moment it happens. `.workflow/scripts/wf.py assumptions --open` lists open ones.
- Anything in the workflow itself that broke, stalled or prompted needlessly: `python3 .workflow/scripts/wf.py friction "<what happened>"`. `/workflow-retro` turns these into kit improvements.

## 5. Linear-First SDLC Traceability
- Create Linear work items FIRST. Assignee is always the user (`me`); label `agent: claude` on Stories Claude builds and `human` on steps only the user can do. Use "blocked by" relations for Story dependencies.
- Ticket flow: In Progress when starting → checkpoint comments with live links → In Review on PR → Done after merge. Parked: Blocked + label `needs-human` + a comment with the reason.
- New/changed behaviour after Stage 5 goes through `/feature`; broken behaviour goes through `/bug`.

## 6. Deployment Confirmation Gate (Never Auto-Deploy)
- **NEVER trigger a production deployment** (`wrangler deploy`, `vercel --prod`, `modal deploy`, `gh workflow run deploy-*`) without explicit user confirmation in chat; autopilot never deploys. CI/CD deploy workflows require manual dispatch + GitHub Environment approval.

## 7. Engineering Discipline (Karpathy Principles)
1. **Think before coding:** state assumptions (and log them, §4); verify against `spec.md`, `plan.md`, `DESIGN.md`.
2. **Simplicity first:** the minimum clean code for the active Story.
3. **Surgical changes:** touch only files in the Story's `touches` area.
4. **Goal-driven verification:** prove every change with fresh command output and browser checks.

## 7b. Research, Tools & Remote Compute
- Research goes under `docs/research/` (registered in `docs/research/INDEX.md`); visual references under `docs/research/references/`. On VMs or when fetches hit 403/429/WAF use `treg` (and `Context7` for library docs); never invent facts.
- **Best-Current-Tool rule:** before adopting a specialized tool (3D, asset generation, scraping, GIS, PDFs, auth) research 2–3 current agent-native options, compare them in plain English, and get confirmation.
- **Remote Compute Offload rule:** when the user mentions Agent 37 / Modal / GPU / VM, or the work needs heavy compute (Blender/CUDA/ML/video/batch → Modal; Docker/Compose, full Linux VM, Android emulator, heavy builds → Agent 37), load `.workflow/compute-offload.md` (or `/offload`), pull artifacts back, and always clean up instances. Autopilot never starts paid compute: it parks the Story.
<!-- WORKFLOW-KIT:END -->

## 8. Project Tech Commands & Rules (Populated in Stage 6 / Story 0; never overwritten by upgrades)
- **Dev server (takes a port):** `<!-- populated in Stage 6, e.g. npm run dev -- --port <port> -->`
- **Typecheck:** `<!-- populated in Stage 6 -->`
- **Lint:** `<!-- populated in Stage 6 -->`
- **Unit/Integration tests:** `<!-- populated in Stage 6 -->`
- **E2E tests:** `<!-- populated in Stage 6 -->`
- **Deploy (manual confirmation required):** `<!-- populated in Stage 6 -->`
