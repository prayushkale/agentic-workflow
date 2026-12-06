# Stages 10–13: Atomic Commits, PR, Review Loop & Merge (through the merge lock)

- **Model / Effort:** `haiku` / `low` *(use `sonnet` if addressing non-trivial PR review comments)*
- **Safety Lock:** `code_locked_to_ticket`
- **Context Target:** < 25%
- **Use:** `git`, `gh` CLI, `Linear MCP`, `obra/superpowers` (`receiving-code-review`, `verification-before-completion`), `mattpocock/skills` (`/retro`)

## Part A: Commits, `AI_USAGE.md` & PR (Stages 10–11)
1. **Hygiene:** `git status` / `git diff --stat origin/main...HEAD`: no debug logs, temp files or edits outside `touches` without a logged reason. Secrets: `gitleaks git --pre-commit --redact --staged` (if installed). Never print `.env` contents or keys.
2. **`AI_USAGE.md`:** a row for this ticket (tools/skills, what AI drafted, what the human verified, test/browser evidence) plus the usage row (`/advance` step D).
3. **Atomic conventional commits** on the story branch and `git push -u origin HEAD`.
4. **PR:** `gh pr create --base main` linked to `<TICKET>` with: plain-English summary, domain citations, Acceptance Criteria checklist (checked only where verified), test + browser evidence, screenshots (`docs/screenshots/<TICKET>/`), link to the Review Checkpoint `docs/reviews/<TICKET>.md`, AI-usage note. Linear → **In Review** with the PR link.

## Part B: CI / Review Feedback (Stage 12)
5. `gh pr checks` and `gh pr view --comments`.
6. `receiving-code-review`: evaluate each comment against `spec.md` / `plan.md`; push back with evidence when a suggestion would regress; fix valid ones, re-verify, push.
7. A real bug or repeated AI mistake → `/retro` for at most 1–2 rules (project `CLAUDE.md` §8 or lint config). A problem with the *workflow itself* → `python3 .workflow/scripts/wf.py friction "<what>"`.

## Part C: Merge (Stage 13)
8. Interactive: ask the user "merge now?" (autopilot: authorised, no question).
9. `.workflow/scripts/story.sh merge --test-cmd "<test command from CLAUDE.md §8>"`. One story merges at a time across all sessions (merge lock): it rebases on the latest `origin/main`, re-runs the tests, marks the story `done`, pushes, and merges the PR once required CI passes (auto-merge when available, otherwise it waits for CI itself).
   - Exit 3 = conflict in files outside this story's area → STOP and explain to the user (autopilot: park).
   - Exit 4 = conflict in this story's own files → `git rebase origin/main`, resolve, test, commit, re-run.
   - Exit 5 / 7 = tests or CI failed → fix, re-run.
10. Linear → **Done** with the PR link.

## Exit Gate (HARD STOP)
- Tell the user: *"`<TICKET>` is merged. Close this pane. In the main session run `.workflow/scripts/story.sh cleanup <TICKET>` (removes this worktree), then `/parallel` to start whatever became ready."*
- All stories done (main session): `/advance 14-release`, `/clear`, `/next`.
