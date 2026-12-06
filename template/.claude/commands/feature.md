---
description: Add a Feature Request (new or changed behaviour) mid-build -> spec -> impact check -> new Linear Stories with dependencies -> re-planned Waves
argument-hint: "\"<the feature idea in plain words>\""
---

# Feature Request (`/feature`)

New or changed behaviour that comes up after Stage 5. It never interrupts a Story Session that is already running. (Broken behaviour is `/bug`; polishing an earlier stage's artifact without new behaviour is `/revisit`.)

Run from the **main checkout** (if on a story branch, tell the user to run it in the main session and stop).

1. **Shape it (≤ 5 plain-English questions, recommended answer for each):** who it's for, what they can do afterwards, what's out of scope, how we'll know it works, and whether it changes any screen. Use the `grilling` / `brainstorming` skill style. Log each assumption in `docs/ASSUMPTIONS.md` (stage `feature`).
2. **Spec:** add the requirement to `specs/<feature>/spec.md` (technology-agnostic, with acceptance criteria). Run `/speckit-clarify` if available.
3. **Impact check (show the user a short table):**
   - Architecture: does `plan.md` / an ADR need changing? If yes, update `plan.md` (add an ADR only if the change is hard to reverse).
   - UI: does any screen change or get added? If yes, STOP here and tell the user to run `/revisit 04a-ui-ux-opendesign "<feature>"` first (then `/resume` brings them back, and they re-run `/feature` to finish steps 4–6).
   - Existing stories: which `.workflow/backlog.json` stories does it touch or depend on?
4. **Stories:** slice into small vertical Stories (same rules as Stage 5: acceptance criteria, `depends_on`, `touches` globs, `ui` flag, domain citations). Present them for approval.
5. **Linear + backlog:** create the Linear issues (assignee `me`, label `agent: claude`, "blocked by" relations), append them to `.workflow/backlog.json` and `tasks.md`, then `python3 .workflow/scripts/wf.py waves --write` and show the new wave plan.
6. Commit: `.workflow/scripts/commit-state.sh "docs(feature): <short name>" specs tasks.md .workflow/backlog.json docs/ASSUMPTIONS.md` and **HARD STOP**:
   *"Added N stories (waves shown above). `/parallel` starts the ready ones now, or autopilot will pick them up."*
