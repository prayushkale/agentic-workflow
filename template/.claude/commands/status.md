---
description: Show workflow progress, Story board (waves, running, parked, ports), autopilot state, locks, Linear, kit version and the exact next command
---

# Workflow Status Dashboard (`/status`)

1. Read `.workflow/state.json` and `.workflow/models.json`. Run via Bash (read-only):
   - `git status --short`, `git rev-parse --abbrev-ref HEAD`
   - `.workflow/scripts/story.sh list` (if `.workflow/backlog.json` exists) and `.workflow/scripts/ready.sh`
   - `python3 .workflow/scripts/wf.py assumptions --open`
   - `python3 .workflow/scripts/wf.py version`
   - `test -f "$(git rev-parse --git-common-dir)/workflow-locks/autopilot-active" && cat "$(git rev-parse --git-common-dir)/workflow-locks/autopilot.json"`
2. Show a compact dashboard:
   - **Project** `<name>` (`new`/`existing`) · deploy target · repo URL (`git remote get-url origin`) · kit version (and "update available" if any)
   - **Stage** `<current_stage>` (`<name>`) · **Safety lock** in one plain phrase · revisit stack
   - **Branch / tree** `<branch>` (clean or N files) — in a Story Session also the story's stage and preview URL
   - **Story board** (Story Loop): table by wave → ticket, status (todo / running / parked / done), stage, preview port; what's ready now; why others wait
   - **Autopilot**: on/off, lanes, until/max-stories, stories merged so far, parked count
   - **Open assumptions** count (top 3)
   - **Linear**: stage tickets (Stages 1–5) or story tickets
   - **Progress checklist**: `[x]` done, `[>]` current, `[ ]` upcoming
   - **Recommended model** `/model <model>` (effort)
   - **Exact next action**: `/next`, `/advance`, `/parallel`, `/autopilot on`, `/feature`, `/bug`, `/resume`, `/clear`
3. Do NOT modify any files.
