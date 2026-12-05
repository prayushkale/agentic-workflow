---
description: Verify current stage deliverables, commit cleanly, update Linear, and unlock the next workflow stage
argument-hint: "[optional-target-stage, e.g. 14-release or 05-stories-and-linear]"
---

# Stage Gate Transition (`/advance`)

This command is the **only** authorized way to move forward to the next workflow stage.

1. Read `.workflow/state.json` and `.workflow/models.json`.
2. Run `.workflow/stage-check.sh verify` via Bash and inspect the output:
   - If any **required files are missing**, STOP immediately and list what still needs to be finished. Do NOT advance.
3. **Commit Stage Work (if there are uncommitted changes):**
   - Inspect `git status` and `git diff --stat` to confirm no secrets, junk files, or out-of-scope edits exist.
   - Create a clean conventional commit for this stage (e.g. `design(stage-04a): finalize OpenDesign system and DESIGN.md`).
4. **Update Linear (SDLC Traceability):**
   - If the current stage has a Linear ticket in `stage_tickets[current_stage]` (or `active_ticket`), post a completion comment with commit hash, artifact paths, and any live links (OpenDesign/Stitch/PR), and move the ticket to **Done** (unless waiting on PR merge).
5. **Advance State:**
   - Run `.workflow/stage-check.sh advance $ARGUMENTS` via Bash.
   - Commit the updated `.workflow/state.json` (`chore(workflow): advance state to <next_stage>`).
6. **Print Clear Handoff Instructions & HARD STOP:**
   - Show the newly unlocked stage name, recommended model (`/model <model>`), and safety lock.
   - Tell the user:
     > *"Stage complete and committed! To keep context under 30–40%, run `/clear` now, optionally switch model with `/model <recommended>`, and type `/next`. (Need to refine an earlier stage later? Run `/revisit <stage> \"<reason>\"` anytime.)"*
   - Do **NOT** begin executing the next stage in this session.
