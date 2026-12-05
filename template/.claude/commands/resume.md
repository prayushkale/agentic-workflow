---
description: Finish a /revisit refinement, commit changes, update Linear, and return cleanly to where you left off
---

# Resume Previous Stage After Revisit (`/resume`)

Use this when you are **completely satisfied** with the refinements made during a `/revisit` loop.

1. Read `.workflow/state.json` and confirm `return_stage` is set. (If `return_stage` is empty, inform the user and suggest `/advance` instead.)
2. Run `.workflow/stage-check.sh verify` to verify required files for the revisited stage exist.
3. **Commit the Refinement:**
   - Stage and commit the updated design/spec/architecture files cleanly (e.g. `design(revisit): add interactive filter drawer to DESIGN.md`).
4. **Update Linear & Check Downstream Impact:**
   - Post a summary comment (including commit hash and any updated OpenDesign/Stitch live URLs) on the revisited stage's Linear ticket and move it back to **Done**.
   - **Important SDLC check:** Ask the user in plain English:
     > *"Did this refinement add new features or change Acceptance Criteria? If yes, should I update `tasks.md` and create/update a Linear story before we resume coding?"*
   - If the user says yes, update `tasks.md` and create/update the Linear story now before resuming.
5. **Restore Saved Return Point:**
   - Run `.workflow/stage-check.sh resume` via Bash.
   - Commit `.workflow/state.json` (`chore(workflow): resume <return_stage> after <revisited-stage> refinement`).
6. **HARD STOP:** Print the restored stage, active ticket, and recommended model, and tell the user to run `/clear` and `/next`.
