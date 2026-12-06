# Workflow Kit v2 — Agreed Design

Status: agreed in grilling session 2026-12-06; implemented in kit 2.0.0 (see docs/adr/0001-0003).
Research: `docs/research/2026-12-06-workflow-improvements-feasibility.md`, `docs/research/2026-12-06-autopilot-feasibility.md`.
Vocabulary: `GLOSSARY.md`.

## 1. Bugs found (root causes)

| # | Symptom | Root cause | Fix |
|---|---|---|---|
| B1 | Spoken summary never heard | macOS `/bin/bash` 3.2 + `set -u` + empty `VOICE_ARGS[@]` = "unbound variable"; `say` never runs | Guard array expansion; add `afplay` chime |
| B2 | Prompt "accesses a potentially sensitive file" stops work | `autoresearch` plugin `privacy-block` hook word-matches `secret`/`.env`/`api_key` in Bash commands (false positive, not a threat) | Project `env.AR_DISABLE_PRIVACY_BLOCK=1`; `check-env.sh` prints set/not-set only; `gitleaks` for leak scans |
| B3 | PR conflicts with `main` | `/advance` commits state on whatever branch is checked out — after squash-merge that is local `main`, which diverges from `origin/main` | Per-story state files on story branches; hook blocks `git commit` on `main` from Stage 6; Stages 0–5 commit+push immediately |
| B4 | macOS banner may silently fail | `osascript display notification` needs Script Editor notification permission | Human Action Card at install |

## 2. Features

1. **`/feature "<desc>"`** — Feature Request loop: update `spec.md` → impact check (UI change → `/revisit 04a`) → new Linear Stories with dependencies → re-plan Waves. Never interrupts the Story in progress.
2. **Private repo at Stage 0** — `gh repo create <name> --private --source=. --remote=origin --push` after first commit; skip if a remote exists; confirm name/owner.
3. **Dependency graph & Waves (Stage 5)** — each Story records `depends_on` and `touches` (hotspots); Linear "blocked by" relations; Waves computed: deps merged + no shared hotspot. Story 0 is always alone.
4. **`/parallel`** — lists ready Stories (next Wave, ≤ `max_parallel_stories`, default 3) and read-only research tasks; launches each as a Story Session: `herdr pane split --direction right --no-focus` running `claude -w <ticket>` in its own worktree.
5. **State model** — `state.json` holds phase-level state only (`phase: implementation` during building). Per-story progress in `.workflow/stories/<TICKET>.json` committed on the story branch. Stage-gate derives active ticket from branch name (`feat/eng-12-…`). Only the main session moves `current_stage`.
6. **Merge discipline** — one merge at a time via merge lock; rebase onto `origin/main`, re-run tests, merge. Conflict in a file outside the Story's `touches` → stop (interactive) / park (autopilot).
7. **Per-story preview ports** — dev server on `base_port + slot`; written to `.workflow/preview.json`; shown in each pane's status line; main session lists all.
8. **Status line** — `04a · ENG-12 · ▶ localhost:5174 · opus · ctx 23% · 5h 41% · wk 12% · $1.82`; Stages 4a/4b show live OpenDesign/Stitch URL. `/advance` appends usage row to `AI_USAGE.md`.
9. **Assumptions & Limitations log** — `docs/ASSUMPTIONS.md` (date, stage, type, statement, status open/confirmed/wrong, Linear link). `/advance` refuses while the current Stage's entries lack status. Open entries shown at Review Checkpoints.
10. **Human Action Card** — mandatory format (What / Why / Steps with exact menu names / Verify / Send back) + prewritten guides in `.workflow/guides/` (Cloudflare token, Vercel token, GitHub Environments, Modal, Agent 37, Linear, macOS notification permission).
11. **Review Checkpoint** — after 4a, 4b, and each UI Story: what was built, how to open it, what was auto-verified, human-only checklist, screenshots, open Assumptions. Blocks `/advance` for UI Stories (interactive mode).
12. **Per-stage screenshots** — Stage 8: 1440px + 375px per UI Story → `docs/screenshots/<ticket>/`, attached to PR + Linear; 4a/4b capture design screens.
13. **Friction log + `/workflow-retro`** — each `/advance` appends one line to `.workflow/friction.log`; `/workflow-retro` (after Stage 5 and after release) reads it + `notifications.log` + git history and writes kit-improvement proposals.
14. **Notifications** — fix B1; distinct loud `afplay` chime (`Sosumi` needs input / `Glass` done), then speech; parallel sessions prefix ticket ID; `PermissionRequest` hook for immediate alert.
15. **Linear identity** — assignee `me`; labels `agent: claude` / `human`.
16. **Skill cheat-sheet** — given to user for their notes (not shipped).
17. **Upgrade path** — `install.sh --upgrade`: refresh commands/hooks/stages/scripts/guides; migrate `state.json` schema (add fields, keep values); replace only the marked workflow block in `CLAUDE.md`; merge settings; stamp `.workflow/VERSION`; session banner warns when behind the kit. Installer-only (no plugin).
18. **Subagent panes** — skipped; Story-level panes cover the need.

## 3. Autopilot

- **Scope:** building loop only (Story 0 → Stage 13, repeated for every backlog Story incl. `/feature`-added ones). Not Stages 0–5, not Stage 14.
- **Never:** production deploy; force-push / rewrite `main` / delete what it didn't create; paid remote compute; Human Action Card tasks. Such a Story is **parked** (Linear `Blocked` + `needs-human` + comment) and the next Story starts.
- **Review Checkpoint:** still produced in full, self-approved, merged; recorded in morning report + Linear comment.
- **Merge bar:** CI green, Stage 8 + browser checks pass, Stage 9 critical/high fixed, all acceptance criteria checked. 3 failed fix attempts → park.
- **GitHub:** Story 0 configures `main`: required status checks, no required review, no force-push; `gh pr merge --squash --auto --delete-branch`.
- **Parallel:** Waves with ≤ 3 Story Sessions; merge lock; unexpected conflict → park.
- **Decisions:** every would-be question answered with the recommended option and logged as `autopilot-decision` in `docs/ASSUMPTIONS.md` + morning report.
- **Morning report:** `docs/autopilot/<date>.md` (merged w/ PR links + screenshots + checkpoints, parked + why, decisions, open Assumptions, usage) + Linear project update. Audio muted; optional ntfy push on park.
- **Where:** Mac default (`caffeinate`, plugged in); VM supported.
- **Control:** `/autopilot on [--until HH:MM] [--max-stories N]`, `/autopilot off` or `.workflow/STOP` (finish current Story, then stop); `/status` shows autopilot state.
- **Driver:** `autopilot.sh` lanes (one per herdr pane), one fresh `claude -p "/autopilot-story <TICKET>"` per Story in its worktree (ADR 0002).
- **Permissions:** per-run flags `--permission-mode auto --permission-prompts none`; user settings untouched; bypass mode only on the disposable VM. Self-merge authorised in the run prompt first; a user-level `autoMode.allow` rule only if that proves insufficient and the user approves.
- **Usage limits:** `CLAUDE_CODE_RETRY_WATCHDOG=1`; on a 5-hour limit the lane sleeps until `resetsAt` and resumes the session; on the weekly limit it parks the in-flight Story and stops; `ANTHROPIC_API_KEY` unset for runs.
- **Stop gate:** `autopilot-gate.sh` blocks a story run from ending until its story file is `done` or `parked` (autopilot runs only).
