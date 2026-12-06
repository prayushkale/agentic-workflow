---
description: Verify the current stage (or this Story Session's stage), commit on the right branch, update Linear, log usage/friction, and unlock the next stage
argument-hint: "[optional target stage, e.g. 14-release or 05-stories-and-linear]"
---

# Stage Gate Transition (`/advance`)

The **only** way to move forward. Never commit on local `main` yourself (the stage-gate hook blocks it).

## A. Story Session (branch `feat|fix|chore/<ticket>-<slug>`, inside its worktree)
1. Read `.workflow/stories/<TICKET>.json` and that stage's Exit Gate in `.workflow/stages/<stage>.md`; confirm every exit item is met (fresh test output, etc.). If not, STOP and list what's missing.
2. **Review Checkpoint gate:** leaving `08-verify-and-browser` on a story with `"ui": true` requires `docs/reviews/<TICKET>.md` whose `Approved:` line starts with `yes`. If not, present the checkpoint and STOP.
3. `.workflow/scripts/check-env.sh` is the only allowed credential check. Run `gitleaks git --pre-commit --redact --staged` (if installed) after staging; never print secrets.
4. Do steps D–E below, commit the stage's work on the story branch (conventional commits, including `AI_USAGE.md` / `.workflow/friction.log`), then `.workflow/scripts/story.sh stage next` and `.workflow/scripts/commit-state.sh "chore(<TICKET>): advance to <next stage>" .workflow/stories/<TICKET>.json` (commits + pushes the story branch).
5. Linear: checkpoint comment on `<TICKET>` (commit, preview/PR links, screenshots).
6. HARD STOP: show the next stage + recommended model, suggest `/clear` then `/next`. After Stage 10 merged the story, tell the user this pane can be closed and the main session runs `.workflow/scripts/story.sh cleanup <TICKET>`.

## B. Main checkout (Stages 0–6, 14, revisits)
1. Read `.workflow/state.json` and `.workflow/models.json`; run `.workflow/stage-check.sh verify`. Missing required files → STOP and list them (uncommitted changes are expected; they are committed in step 6).
2. **Review Checkpoint gate** for `04a-ui-ux-opendesign` / `04b-ui-ux-stitch-and-assets`: `docs/reviews/<stage>.md` must say `Approved: yes`.
3. **Assumptions gate:** `python3 .workflow/scripts/wf.py assumptions --stage <current_stage> --check` must pass (every row has status open/confirmed/wrong). Before running it, add rows for any assumption or limitation this stage made that isn't logged yet.
4. Linear: completion comment (artifacts, live links) on `stage_tickets[current_stage]`, move it to **Done**.
5. Run `.workflow/stage-check.sh advance $ARGUMENTS`.
6. Steps D–E, then commit everything with `.workflow/scripts/commit-state.sh "<type>(stage-<id>): <summary>"` (it pushes straight to `main` in Stages 0–5, and opens + auto-merges a short PR once `main` is protected).
7. HARD STOP: show the new stage, model (`/model <model>`), safety lock. Tell the user: *"Stage complete! Run `/clear`, optionally `/model <recommended>`, then `/next`."* Do NOT start the next stage.

## D. Usage row (both contexts)
Append a row to the "Usage per Stage / Story" table at the end of `AI_USAGE.md` from `.workflow/.usage.json` (written by the status line): date, stage/ticket, model, context %, 5-hour %, weekly %, session cost. Missing file → write "n/a".

## E. Friction check (both contexts)
Ask yourself: did anything in the *workflow* break, stall, or prompt needlessly during this stage (blocked commands, confusing instructions, hook false positives, waiting)? For each, run `python3 .workflow/scripts/wf.py friction "<what happened>"`. Skip silently if nothing.
