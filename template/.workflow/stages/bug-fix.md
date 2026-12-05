# Post-Build Bug Workflow (`/bug`)

- **Model / Effort:** `sonnet` / `medium` *(switch to `opus` / `high` for elusive root causes)*
- **Safety Lock:** `code_locked_to_ticket` (enforces Linear Bug ticket + isolated `fix/` branch!)
- **Context Target:** < 35% (ONE bug per fresh session!)
- **Use:** `Linear MCP`, `obra/superpowers` (`using-git-worktrees`, `systematic-debugging`, `test-driven-development`, `verification-before-completion`, `finishing-a-development-branch`), `Claude in Chrome` / `Playwright CLI`, `gh` CLI

## Strict Step-by-Step Loop

1. **Understand & Triage (NO Code Edits Yet!):**
   - Listen to the user's bug report (and inspect any screenshots/logs they share).
   - If anything is unclear, ask 1–3 brief plain-English questions (e.g., expected behavior, mobile vs desktop, exact steps).
   - Confirm the issue locally (reproduce via logs, tests, or Chrome/Playwright if possible).
2. **Create a Linear Bug Ticket FIRST:**
   - Using `Linear MCP`, create a **Bug** issue in the project with:
     - Clear title (`Bug: <concise symptom>`)
     - **Steps to Reproduce**
     - **Expected vs. Actual Behavior**
     - **Severity** (Critical / High / Medium / Low)
     - **Suspected Area / Spec or Citation Link**
   - Move the bug ticket to **In Progress**.
   - Lock the ticket in state: run `.workflow/stage-check.sh set-ticket <BUG-ID> "Bug: <short title>"` and ensure `phase_mode` is `"code_locked_to_ticket"`.
3. **Isolate in a Clean Branch / Worktree:**
   - Use `using-git-worktrees` to create branch `fix/<bug-id>-<short-slug>` off updated `main`.
4. **Root-Cause Investigation (`systematic-debugging`):**
   - Trace the true root cause—never apply blind band-aids.
   - Explain the root cause to the user in **plain English** (what went wrong and why) before writing the fix.
5. **Write Failing Regression Test FIRST (RED):**
   - Add a unit, integration, or Playwright E2E test that reproduces the exact bug.
   - Run the test and show the real **RED** failure proving the test catches the bug.
6. **Minimal Fix & Verification (GREEN):**
   - Apply the smallest clean fix to turn the new test + full test suite + typecheck + lint **GREEN**.
   - Verify the fix visually in `Claude in Chrome` (or Playwright screenshot on VM) and check console/network for zero errors.
7. **Atomic Commit, `AI_USAGE.md`, PR & Close:**
   - Log the bug fix in `AI_USAGE.md`.
   - Commit cleanly (`fix(<area>): <summary> (fixes <BUG-ID>)`), push, and open a PR via `gh pr create` linked to `<BUG-ID>`.
   - Move `<BUG-ID>` to **In Review**.
   - After CI is green and user approves, merge via `gh pr merge --squash --delete-branch`, remove worktree, move `<BUG-ID>` to **Done**, clear `active_ticket`, and remind the user to run `/clear`.
