---
description: Finish a /revisit refinement, commit changes, update Linear and stories, and return cleanly to where you left off
---

# Resume Previous Stage After Revisit (`/resume`)

Use when the user is satisfied with the refinements made during `/revisit` (main checkout).

1. Read `.workflow/state.json`; `return_stage` must be set (else suggest `/advance`).
2. `.workflow/stage-check.sh verify` → required files for the revisited stage exist. If it is `04a`/`04b`, the Review Checkpoint `docs/reviews/<stage>.md` must say `Approved: yes`.
3. Linear: summary comment (what changed, live OpenDesign/Stitch URLs) on the revisited stage's ticket → **Done**.
4. **Downstream impact (ask in plain English):** *"Did this refinement add work or change acceptance criteria? If yes I'll update `tasks.md`, `.workflow/backlog.json` and Linear stories now."* If yes: update them, recompute waves with `python3 .workflow/scripts/wf.py waves --write`, and add "blocked by" relations in Linear.
5. Run `.workflow/stage-check.sh resume`.
6. Commit everything: `.workflow/scripts/commit-state.sh "design(revisit): <summary>; resume <return_stage>"`.
7. **HARD STOP:** print the restored stage and recommended model; tell the user to `/clear` and `/next`.
