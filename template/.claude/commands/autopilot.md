---
description: Autopilot control - on (build all ready Stories unattended, overnight), off (finish current stories then stop), status, report
argument-hint: "on [--until HH:MM] [--max-stories N] [--lanes N] | off | status | report"
---

# Autopilot (`/autopilot`)

Autopilot builds the Linear backlog without waiting for the user: each lane claims the next ready Story, runs it in a fresh headless session (`/autopilot-story <TICKET>`), merges it after CI, and moves on. It covers the Story Loop only (Story 0 must already be merged; never Stages 0–5 or 14).

Parse `$ARGUMENTS`:

## `on [...]`
1. Preflight in plain English: Stage ≥ 07 with Story 0 merged, main checkout clean on `main`, `.workflow/backlog.json` has todo stories, `gh auth status` ok, inside herdr (otherwise lanes run in the background with log files). Show `.workflow/scripts/ready.sh` output.
2. Explain the rules it follows overnight (one short list): never deploys, never force-pushes or deletes, never starts paid compute, never does Human Action Card steps → **parks** the story (Linear Blocked + `needs-human`) and moves on; answers its own questions with the recommended option and logs them as `autopilot-decision` rows; self-approves Review Checkpoints; merges only when CI is green, the browser checks pass, review findings are fixed and acceptance criteria are checked; parks after 3 failed fix attempts or on an unexpected merge conflict; silent sounds, phone push (ntfy) only when something parks; morning report in `docs/autopilot/<date>.md`.
3. Before the first run, give the Human Action Card from `.workflow/guides/overnight-autopilot.md` (power, lid open, trust dialog, `ANTHROPIC_API_KEY`, optional ntfy).
4. The lanes must be started by the user, not by you (they run headless sessions with prompts turned off). Tell them to type exactly:
   `! .workflow/scripts/autopilot-start.sh <same options>`
   It opens one herdr pane per lane beside this one.

## `off`
Create the stop file: `touch .workflow/STOP`. Explain: every lane finishes the story it is on, then stops; the last lane writes the morning report. To stop immediately instead, the user presses Ctrl+C in each lane pane (the interrupted story stays on its branch, parked).

## `status`
Read `$(git rev-parse --git-common-dir)/workflow-locks/autopilot.json`, the `lanes/` folder and `registry.json`; run `.workflow/scripts/story.sh list`. Show: on/off, lanes alive, until/max-stories, stories merged / running / parked (with reasons), and the latest lines of `.workflow/autopilot/logs/`.

## `report`  (run automatically by the last lane; also safe to run by hand)
1. Gather: `.workflow/scripts/story.sh list --json`, story files of merged and parked stories, `docs/reviews/*.md` changed since the autopilot start (`started` in `autopilot.json`), `docs/ASSUMPTIONS.md` rows of type `autopilot-decision` and open rows since the start, merged PRs (`gh pr list --state merged --search "merged:>=<start date>"`), `.workflow/autopilot/logs/` result lines (turns, cost) and any usage-limit stops, and `/permissions`-style blocked actions noted in the logs.
2. Write `docs/autopilot/<YYYY-MM-DD>.md`:
   - **Summary** (merged N, parked N, not started N, why it stopped)
   - **Merged** (ticket, title, PR link, preview/screenshots, link to its Review Checkpoint, the human-taste checklist to look at)
   - **Parked** (ticket, reason, exactly what the human must do: Human Action Card if needed)
   - **Decisions autopilot made** (question → choice → why; how to reverse)
   - **Open assumptions & limitations**
   - **Usage** (lanes, total turns, cost estimate, limits hit)
   - **Suggested next steps** (`/feature` / `/bug` candidates, stories now ready)
3. Post a short Linear project update with the same summary and a link to the file.
4. Commit: `.workflow/scripts/commit-state.sh "docs(autopilot): morning report <date>" docs/autopilot`.
