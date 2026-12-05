---
description: Execute ONLY the current workflow stage from .workflow/state.json (progressive disclosure, <35% context)
---

# Smart Stage Runner (`/next`)

Follow these steps strictly and in order:

1. Read `.workflow/state.json` and `.workflow/models.json` (do NOT read any other stage files yet).
2. Identify `current_stage`. Read **ONLY** `.workflow/stages/<current_stage>.md`.
3. Before doing any work, print a concise Stage Header for the user:
   - **Stage:** `<name>` (`<current_stage>`)
   - **Revisit Mode:** *(only if `return_stage` is set: show `Refining this stage; will return to <return_stage> via /resume`)*
   - **Recommended Model / Effort:** `<model>` / `<effort>` *(note: user can run `/model <model>` before continuing if desired)*
   - **Safety Lock:** `<phase_mode>`
   - **Linear Ticket:** `<active_ticket or stage ticket>`
4. Follow `.workflow/stages/<current_stage>.md` strictly:
   - **Beginner-Friendly Rule:** Briefly explain technical terms in plain English.
   - **Live Links Rule:** Whenever starting work in OpenDesign, Stitch, preview deploy, or Linear, immediately share the clickable live URL.
   - **Best-Current-Tool Rule:** Before adopting a specialized tool (e.g., 3D engine, asset generator), research the latest fast agent-native options and confirm with the user.
   - **Continuous Iterative Feedback:** Present drafts clearly and ask the user what they want to tweak or refine. Iterate as many times as needed!
5. **HARD STOP at the Stage Exit Gate:**
   - Do **NOT** advance `.workflow/state.json` on your own—even if the user casually says *"looks good"* or *"plan is fine"*.
   - End with:
     - Normal flow: *"Give me any feedback to refine this further. When you are completely satisfied, run `/advance` to commit, update Linear, and unlock the next stage."*
     - Revisit flow (`return_stage` is set): *"Give me any feedback to refine this further. When satisfied, run `/resume` to commit, update Linear, and return to `<return_stage>` (or `/advance` if you also want to refine the next sequential stage like Stitch)."*
