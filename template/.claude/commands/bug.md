---
description: Report a post-build issue -> Linear Bug -> fix/ worktree -> root cause -> failing test -> fix -> PR -> merge
argument-hint: "<short description of the bug you noticed>"
---

# Post-Build Bug Workflow (`/bug`)

Read **ONLY** `.workflow/stages/bug-fix.md` and `.workflow/state.json`, then run the Bug-Fix Workflow for: `$ARGUMENTS`

Remember:
- Explain root causes in plain English.
- **No code before:** the Linear Bug exists, its worktree exists (`.workflow/scripts/story.sh start <BUG-ID> <slug> --fix` → branch `fix/<bug-id>-<slug>`), and a failing regression test (RED) proves the bug.
- A bug is broken existing behaviour. If the user actually wants new or changed behaviour, use `/feature` instead.
- One bug per fresh session (< 35% context).
