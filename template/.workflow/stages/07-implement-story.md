# Stage 7: Single-Story Implementation (TDD: RED -> GREEN)

- **Model / Effort:** `sonnet` / `medium` *(switch to `opus` / `high` only for complex domain math or tricky architecture)*
- **Safety Lock:** `code_locked_to_ticket` (requires `active_ticket` + isolated worktree/branch!)
- **Context Target:** < 35% (ONE Linear story per session!)
- **Use:** `obra/superpowers` (`using-git-worktrees`, `test-driven-development`, `subagent-driven-development`), `Context7 MCP`, domain/UI skills (`cloudflare/skills`, `frontend-design`, `vercel-labs/agent-skills`, `threejs-skills` ONLY if story uses 3D), `Linear MCP`
- **Keep Out:** Any files or requirements belonging to other stories!

## Steps

1. **Select ONE Linear Story & Lock State:**
   - Check Linear / `tasks.md` for the next unblocked Backlog story (or confirm which ticket ID the user wants).
   - Run `.workflow/stage-check.sh set-ticket <TICKET-ID> "<Story Title>"`.
   - Move `<TICKET-ID>` to **In Progress** via `Linear MCP`.
2. **Isolate in a Git Worktree / Feature Branch:**
   - Use `using-git-worktrees` to create branch `feat/<ticket-id>-<short-slug>` off updated `main`.
3. **Read ONLY Relevant Context:**
   - Read the story's Acceptance Criteria, `DESIGN.md` (relevant tokens & 4 states), and ONLY the cited sections of `docs/research/domain/SOURCES.md` and `plan.md`.
4. **Enforce Shift-Left TDD (`test-driven-development`):**
   - Write failing unit/integration tests **FIRST** covering every Acceptance Criterion and every cited domain rule.
   - Run the test suite and show the user the real **RED** failures before writing production code.
5. **Implement Minimum Clean Code (RED -> GREEN):**
   - Write the simplest clean code (following Karpathy principles in `CLAUDE.md` and tokens in `DESIGN.md`) to turn all tests **GREEN**.
   - Keep domain/business rules strictly separated from UI and I/O per `plan.md`.
   - **Heavy Compute Offload (Auto-Triggered if Needed):** If this story involves Blender/GPU renders, CUDA/ML scripts, Docker Compose/Linux builds, Android emulation, or heavy Rust/C++ compilation (or `compute_profile` is enabled), consult `.workflow/compute-offload.md` (or use `/offload`) to run those steps on **Modal** or **Agent 37** and pull artifacts back into the active worktree cleanly.
   - Do NOT touch unrelated files or start the next story.

## Exit Gate (HARD STOP)
- Show passing RED -> GREEN test output and `git diff --stat`.
- Do NOT open a PR yet—Stage 8 (Testing & Live Browser Audit) comes next!
- Tell the user to run `/advance`, `/clear` (optional if context > 30%), and `/next` for Stage 8.
