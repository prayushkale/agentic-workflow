---
description: Jump back to an earlier stage (e.g. UI/UX or Spec) to make improvements, then return cleanly with /resume
argument-hint: "<stage-id, e.g. 04a-ui-ux-opendesign> \"<what you want to improve>\""
---

# Developer-Style Stage Rewind (`/revisit`)

Use this whenever you realize mid-build (e.g., during implementation) that an earlier stage—such as **UI/UX (`04a-ui-ux-opendesign` or `04b-ui-ux-stitch-and-assets`)**, **Spec (`01b-grill-and-spec`)**, or **Architecture (`03-architecture`)**—needs an addition or refinement.

Follow these steps strictly:

1. Parse `$ARGUMENTS` into `<target-stage>` and `<reason>`. If the user didn't specify a valid stage ID, list the common targets clearly (`01b-grill-and-spec`, `02-tech-research`, `03-architecture`, `04a-ui-ux-opendesign`, `04b-ui-ux-stitch-and-assets`, `05-stories-and-linear`) and ask which one they want.
2. Check `git status`: if there is uncommitted WIP code on the current branch, warn the user and offer to commit it cleanly as a WIP checkpoint (`wip: pause before revisiting <target-stage>`) or stash it first so nothing is lost.
3. Run `.workflow/stage-check.sh revisit <target-stage> "<reason>"` via Bash:
   - This saves `return_stage` and `return_ticket` in `.workflow/state.json` and re-engages the target stage's safety lock (e.g., `docs_only` for UI/UX!).
4. **Update Linear (SDLC Traceability):**
   - On the target stage's Linear ticket (`stage_tickets[target]`), move it back to **In Progress** (or create a linked Revision sub-issue if already archived) and comment: *"Revisiting from `<previous-stage>`: `<reason>`"*.
5. Commit `.workflow/state.json` (`chore(workflow): revisit <target-stage> for refinement`).
6. **HARD STOP:** Tell the user:
   > *"Rewound cleanly to `<target-stage>` (your return point `<return_stage>` is saved!). Run `/clear`, switch to the recommended model if desired, and type `/next` to make your improvements. When you're completely satisfied, run `/resume` to return to implementation (and update Linear stories if the design change adds new work)."*
