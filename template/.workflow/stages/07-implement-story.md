# Stage 7: Story Implementation (TDD: RED -> GREEN) — inside a Story Session

- **Model / Effort:** `sonnet` / `medium` *(switch to `opus` / `high` only for complex domain math or tricky architecture)*
- **Safety Lock:** `code_locked_to_ticket` (ticket = this worktree's branch `feat/<ticket>-<slug>`)
- **Context Target:** < 35% (ONE story per session)
- **Use:** `obra/superpowers` (`test-driven-development`, `subagent-driven-development`), `Context7 MCP`, domain/UI skills (`cloudflare/skills`, `frontend-design`, `vercel-labs/agent-skills`, `threejs-skills` ONLY if the story uses 3D), `Linear MCP`
- **Keep Out:** files outside this story's `touches`, other stories' requirements

> Main checkout during the Story Loop? You're the coordinator: `/next` shows the board; use `/parallel` or `/autopilot on`. This file is for Story Sessions.

## Steps

1. **Confirm the Story Session:** branch is `feat/<ticket>-<slug>`, `.workflow/stories/<TICKET>.json` exists (created by `story.sh start` / `/parallel`). Read its `touches`, `ui`, `port`. Linear: `<TICKET>` → **In Progress** (label `agent: claude`) with a comment giving the branch and preview URL.
2. **Read only relevant context:** the story's Acceptance Criteria (Linear / `tasks.md`), the relevant parts of `DESIGN.md` (tokens & 4 states), and only the cited sections of `docs/research/domain/SOURCES.md` and `plan.md`. Install dependencies in this worktree if needed (`npm ci` or equivalent).
3. **Shift-left TDD (`test-driven-development`):** failing tests FIRST for every acceptance criterion and cited domain rule; run them and show the real **RED** output.
4. **Minimum clean code → GREEN:** simplest code that passes, following `CLAUDE.md` §7 and `DESIGN.md`; domain rules separate from UI and I/O per `plan.md`.
   - Stay inside `touches`. If the story genuinely needs a shared file outside it, keep the change minimal and note it as a `limitation` row in `docs/ASSUMPTIONS.md` (it raises the merge-conflict risk for parallel stories).
   - Heavy compute (Blender/GPU, CUDA/ML, Docker Compose, Android, heavy builds): `.workflow/compute-offload.md` / `/offload` (interactive only; autopilot parks instead).
5. Commit on the story branch as you reach green milestones.

## Exit Gate (HARD STOP)
- Show RED → GREEN test output and `git diff --stat origin/main...HEAD`.
- No PR yet. Tell the user: `/advance` (→ Stage 8 verification & preview), `/clear` if context > 30%, then `/next`.
