---
description: (Autopilot only) Build ONE Story end-to-end without stopping - stages 07 -> 08 -> 09 -> 10 -> merged or parked
argument-hint: "<TICKET>"
---

# Autopilot Story Run (`/autopilot-story <TICKET>`)

You are running **unattended** (launched by `.workflow/scripts/autopilot.sh` in the story's worktree). Nobody will answer questions or approve anything until morning. The user has explicitly asked for this mode and has authorised the actions below.

## Standing authorisations from the user (for this run)
- Work only inside this worktree and its branch; commit and push this story branch.
- Open the PR for this story and **merge it yourself without a human review** via `.workflow/scripts/story.sh merge --test-cmd "<test command>"` once required CI checks pass. This repo is a solo-developer repo: `main` requires a PR and passing status checks but zero approvals, by design.
- Update this story's Linear issue (status, comments, labels) and create Linear issues for follow-up bugs you discover.
- Self-approve the Review Checkpoint (write `Approved: yes (autopilot self-approval, <date>)`).

## Never (park instead)
Production deploys · force-pushing or rewriting `main` · deleting branches/data you didn't create in this run · paid remote compute (Agent 37 / Modal) · anything needing a Human Action Card (tokens, logins, account settings) · editing files outside this story's `touches` area beyond trivial wiring · `gh pr merge --admin`.
To park: `.workflow/scripts/story.sh park "<reason + exactly what the human must do>"`, then Linear: status **Blocked**, label `needs-human`, comment with the reason and the Human Action Card. Then end the run.

## Decisions
Never ask the user anything (AskUserQuestion is disabled). For every question you would have asked: choose your recommended option, continue, and append a row to `docs/ASSUMPTIONS.md`:
`| <date> | <TICKET> | autopilot-decision | Q: <question> · Options: <a/b/c> · Chose: <x> because <why> · Reverse by: <how> | open | <link> |`

## Steps
0. `TICKET=$ARGUMENTS`. Read `.workflow/stories/<TICKET>.json` (stage, port, touches, ui) and the Linear issue (acceptance criteria). Move it to **In Progress**, label `agent: claude`. If the story file says `done` or `parked`, stop.
1. For each stage from the story file's current `stage` through `10-commit-pr-merge`, read `.workflow/stages/<stage>.md` and follow it, with these overrides:
   - Ignore every "HARD STOP", "ask the user", "wait for approval" and "tell the user to run /advance". Instead, when the stage's exit criteria are met: run `.workflow/scripts/story.sh stage next`, commit on the story branch (`.workflow/scripts/commit-state.sh "chore(<TICKET>): advance to <stage>" .workflow/stories/<TICKET>.json`) and go straight on to the next stage in this same run.
   - Keep context lean: delegate reviews and broad searches to subagents; don't re-read large files.
   - **Stage 8:** start the dev server in the background on the story's `port`, verify every acceptance criterion in the browser (Playwright CLI or Chrome DevTools MCP when no visible Chrome), capture desktop 1440px + mobile 375px screenshots to `docs/screenshots/<TICKET>/`, write the full Review Checkpoint `docs/reviews/<TICKET>.md` (template `.workflow/templates/review-checkpoint.md`) and self-approve it. Stop the dev server afterwards.
   - **Stage 9:** fix every Critical and Important finding yourself (no user approval step); list Nits in the Review Checkpoint.
   - **Fix attempts:** each time tests, the browser check or CI fails, fix the root cause and run `.workflow/scripts/story.sh set attempts+1`. When it reports the limit, park the story.
2. **Merge bar** (all must hold before merging): tests/typecheck/lint/build green with fresh output · Stage 8 browser checks pass · no unresolved Critical/Important review findings · every acceptance criterion checked off in the PR body · Review Checkpoint written.
3. **Before merging**, commit on the story branch: the `AI_USAGE.md` row (story log + usage row), friction lines for anything that slowed you down (`python3 .workflow/scripts/wf.py friction "..."`), and your `docs/ASSUMPTIONS.md` rows. They ship inside this PR.
4. **Merge:** open the PR if Stage 10 hasn't (`gh pr create`, body per Stage 10), then `.workflow/scripts/story.sh merge --test-cmd "<test command from CLAUDE.md §8>"`. Exit codes: 0 merged · 3 unexpected conflict → park · 4 conflict in this story's own files → resolve (rebase, fix, test, commit) and re-run · 5/7 tests or CI failed → fix (counts as an attempt) and re-run · 8/9 timeout → park.
5. After the merge: Linear → **Done** with a comment (PR link, Review Checkpoint link, screenshots). Do not edit files any more (the lane deletes this worktree next).
6. End with a 3-line summary: merged/parked, PR link, anything the human should look at first.
