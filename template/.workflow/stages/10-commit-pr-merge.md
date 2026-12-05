# Stages 10–13: Atomic Commits, PR Creation, Review Loop & Merge

- **Model / Effort:** `haiku` / `low` *(use `sonnet` if addressing non-trivial PR review comments)*
- **Safety Lock:** `code_locked_to_ticket`
- **Context Target:** < 25%
- **Use:** `git`, `gh` CLI, `Linear MCP`, `obra/superpowers` (`receiving-code-review`, `verification-before-completion`, `finishing-a-development-branch`), `mattpocock/skills` (`/retro`)

## Part A: Atomic Commits, `AI_USAGE.md` & PR Creation (Stages 10–11)
1. **Pre-Commit Hygiene:**
   - Run `git status` and `git diff --stat` to confirm zero secrets, debug logs, temp files, or unrelated edits.
2. **Update `AI_USAGE.md`:**
   - Add a crisp row for `active_ticket`: tools/skills used, what AI drafted, what the user verified/corrected, and test/browser evidence.
3. **Atomic Conventional Commits & Push:**
   - Group changes into logical atomic commits (e.g., `test(...)`, `feat(...)`, `docs(...)`) and push the branch to `origin`.
4. **Open Pull Request (`gh pr create`):**
   - Create a PR targeting `main` linked to `active_ticket`, including:
     - Plain-English summary & domain citations implemented
     - Verbatim Acceptance Criteria checklist (checked only where verified)
     - Test & Chrome verification evidence
     - Brief AI Usage & Human Audit note
   - Move `active_ticket` to **In Review** via `Linear MCP`.

## Part B: CI / Review Feedback & Retrospective (Stage 12)
*(Run after CI finishes or reviewer comments arrive)*
5. Fetch status/comments via `gh pr checks` and `gh pr view --comments`.
6. Follow `receiving-code-review`: evaluate every comment technically against `spec.md` and `plan.md` before accepting—push back with evidence if a suggestion would cause a regression, fix valid issues, re-verify (`verification-before-completion`), and push.
7. If a real bug or repeated AI mistake occurred, run `/retro` to propose at most 1–2 crisp rules for `CLAUDE.md` or linter config.

## Part C: Merge & Cleanup (Stage 13)
*(Run ONLY after CI is green and the user approves merging)*
8. Follow `finishing-a-development-branch`:
   - Squash-merge via `gh pr merge --squash --delete-branch`
   - Update local `main` and verify `main` CI is green
   - Remove the story's git worktree
   - Move `active_ticket` to **Done** via `Linear MCP`

## Exit Gate (HARD STOP)
- **More stories remaining?** Tell the user: *"Run `/advance` (loops back to Stage 7), then `/clear`, switch to `/model sonnet`, and run `/next` for the next Linear story."*
- **All stories Done?** Tell the user: *"Run `/advance 14-release`, then `/clear`, and run `/next` for the Final Release Gate!"*
