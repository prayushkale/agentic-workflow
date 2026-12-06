# Stage 9: Spec Convergence, Subagent Code Review & Security Audit

- **Model / Effort:** `opus` / `high`
- **Safety Lock:** `code_locked_to_ticket`
- **Context Target:** < 35% *(delegate reviews to subagents so main context stays clean!)*
- **Use:** `/speckit-converge`, `vercel-labs/agent-skills`, `pr-review-toolkit` (subagents), `trailofbits/skills` (`differential-review`, `insecure-defaults`, `fp-check` on API/Worker/auth/input changes)
- **Keep Out:** Blindly auto-applying fixes before user approval

## Steps

1. **Spec & Design Convergence (`/speckit-converge`):**
   - Audit `git diff origin/main...HEAD` against `spec.md`, `plan.md`, `DESIGN.md`, and `active_ticket`'s Acceptance Criteria. Flag any drift or missing edge cases.
2. **UI/React Best-Practices Check (if UI files changed):**
   - Audit changed frontend files against `vercel-labs/agent-skills` (accessibility, composition, performance, avoiding layout shift).
3. **Independent Subagent Review (`pr-review-toolkit`):**
   - Run review subagents checking: logic bugs, silent error swallowing, missing test cases, weak types, dead code/over-engineering.
4. **Security Audit (`trailofbits/skills`):**
   - Whenever Worker/API routes, DB queries, auth, or user input handling changed, run `differential-review` and `insecure-defaults` (and `fp-check` to filter false positives).
5. **Plain-English Severity Report + Human Diff Review:**
   - Summarize findings grouped by **Critical / Important / Nit**, with plain-English explanations of *why* each issue matters.
   - **STOP and ask the user** which fixes to apply. Apply approved fixes and re-run tests.
   - Remind the user they can run `git diff origin/main...HEAD` in this worktree for a quick human sanity check.
   - Add unfixed Nits and any accepted risk to the Review Checkpoint (`docs/reviews/<TICKET>.md`) and, if they are limitations, to `docs/ASSUMPTIONS.md`.

## Exit Gate (HARD STOP)
- Confirm zero unresolved Critical/Important issues and green tests.
- Tell the user to run `/advance`, `/clear`, switch to `/model haiku` (or `sonnet`), and run `/next` for Stages 10–13 (Commit, PR & Merge).
