---
description: Run ONLY the current workflow stage (or this Story Session's stage), with progressive disclosure (<35% context)
---

# Smart Stage Runner (`/next`)

1. **Work out where you are** (read nothing else yet):
   - Run `git rev-parse --abbrev-ref HEAD`. If the branch is `feat|fix|chore/<ticket>-<slug>` you are in a **Story Session**: read `.workflow/stories/<TICKET>.json`; the stage to run is its `stage` (`bug-fix` → `.workflow/stages/bug-fix.md`).
   - Otherwise read `.workflow/state.json` + `.workflow/models.json`; the stage is `current_stage`.
   - **Main checkout during the Story Loop** (`current_stage` is `07-implement-story` and you are on `main`): you are the **coordinator**, not a builder. Run `.workflow/scripts/story.sh list` and `.workflow/scripts/ready.sh`, show the board, and offer: `/parallel` (open a Story Session per ready story), `/autopilot on` (build overnight), `/feature "<idea>"`, `/advance 14-release` (only when every story is done). Stop there.
2. Read **ONLY** `.workflow/stages/<stage>.md`.
3. Print a short Stage Header: **Stage** name (id) · **Story** `<TICKET> <title>` (Story Sessions) · **Revisit** return point (if `return_stage` is set) · **Model/Effort** recommendation (`/model <model>`) · **Safety Lock** · **Linear** ticket · **Preview** URL (story `port`, or `.workflow/preview.json`).
4. Follow the stage file strictly, plus these always-on rules from `CLAUDE.md`:
   - Explain terms in plain English; any action only the human can do is a **Human Action Card** (reuse `.workflow/guides/`).
   - Print live URLs immediately and keep `.workflow/preview.json` current.
   - Log every assumption/limitation in `docs/ASSUMPTIONS.md` as it happens; log workflow friction with `python3 .workflow/scripts/wf.py friction "<what>"`.
   - Present drafts and iterate on feedback as many times as needed.
5. **HARD STOP at the stage's Exit Gate.** Never advance on your own, even after "looks good". If the stage has a **Review Checkpoint**, present it and wait for approval. End with:
   - Normal: *"Give me any feedback to refine this further. When you're satisfied, run `/advance`."*
   - Revisit (`return_stage` set): *"…When satisfied, run `/resume` to return to `<return_stage>` (or `/advance` to also refine the next stage)."*
