---
description: Find every Story that can be built right now and open a Story Session (own worktree, branch, preview port, herdr pane) for each
argument-hint: "[max number of sessions to open]"
---

# Parallel Story Sessions (`/parallel`)

Run from the **main checkout** during the Story Loop (Stage 6 for Story 0, Stage 7+ afterwards).

1. Show the plan first: run `.workflow/scripts/ready.sh` and `.workflow/scripts/story.sh list`. Explain in plain English which stories are ready, which wait for which dependencies, and which are held back because they would edit the same files as a running story.
2. Open the sessions: run `.workflow/scripts/parallel.sh $ARGUMENTS`.
   - For each ready story (up to the free slots, `max_parallel_stories` in `.workflow/models.json`) it creates the worktree `.claude/worktrees/<TICKET>` on branch `feat/<ticket>-<slug>`, assigns a preview port, and, inside herdr, opens a pane beside this one running `claude "/next"` there.
   - Outside herdr it prints the exact command for each story to run in a new terminal tab. Show those to the user as a short Human Action Card.
   - If the command is blocked, give the user the line to run themselves: `! .workflow/scripts/parallel.sh`
3. Linear: move each opened story to **In Progress** and comment its branch + preview URL.
4. Explain how it works from here: each pane works through its story's stages (`/next` → `/advance`), stops at its own Review Checkpoint, and merges one at a time through the merge lock. When a story is merged, run `.workflow/scripts/story.sh cleanup <TICKET>` here (or `/parallel` again, which shows what's newly ready).
5. Research or other read-only work can also run beside this session: suggest `/fork "<research question>, write findings to docs/research/<topic>.md"` for the session's own context, or a new herdr pane running `claude` for a separate one.
