---
description: Report a post-build issue -> create Linear Bug ticket -> root-cause -> failing test -> fix -> PR
argument-hint: "<short description of the bug you noticed>"
---

# Post-Build Bug Workflow (`/bug`)

Read **ONLY** `.workflow/stages/bug-fix.md` and `.workflow/state.json`.

Then execute the structured Bug-Fix Workflow for the user's reported issue: `$ARGUMENTS`

Remember:
- Explain technical root causes in plain English (`CLAUDE.md` beginner-friendly rule).
- **Never fix code before creating the Linear Bug ticket, setting `active_ticket`, creating an isolated `fix/<ticket>-<slug>` branch/worktree, and proving a failing regression test (RED).**
- Keep context under 35% (one bug per fresh session).
