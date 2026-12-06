---
description: Jump back to an earlier stage (e.g. UI/UX or Spec) to make improvements, then return cleanly with /resume
argument-hint: "<stage-id, e.g. 04a-ui-ux-opendesign> \"<what you want to improve>\""
---

# Developer-Style Stage Rewind (`/revisit`)

Use this from the **main checkout** when an earlier stage (Spec `01b-grill-and-spec`, Architecture `03-architecture`, UI/UX `04a-ui-ux-opendesign` / `04b-ui-ux-stitch-and-assets`, Stories `05-stories-and-linear`) needs a refinement. (Adding *new* behaviour after Stage 5 is `/feature`; it calls this for you when the UI changes.)

1. Parse `$ARGUMENTS` into `<target-stage>` and `<reason>`. If the stage is missing or invalid, list the common targets above and ask.
2. If you are inside a Story Session (story branch): tell the user to run `/revisit` from the main session instead; the Story Session keeps working (or pauses) independently. Stop.
3. `git status`: if there are uncommitted changes on main, stop and ask what to do (main must stay clean).
4. Run `.workflow/stage-check.sh revisit <target-stage> "<reason>"` (saves `return_stage` and re-locks to that stage's safety mode).
5. Linear: move `stage_tickets[target]` back to **In Progress** (or create a linked "Revision" issue) and comment *"Revisiting from `<previous-stage>`: `<reason>`"*.
6. `.workflow/scripts/commit-state.sh "chore(workflow): revisit <target-stage>" .workflow/state.json`
7. **HARD STOP:** *"Rewound to `<target-stage>` (return point `<return_stage>` saved). Running Story Sessions are not affected. Run `/clear`, then `/next` to make the changes, and `/resume` when you're happy."*
