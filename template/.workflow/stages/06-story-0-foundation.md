# Stage 6: Story 0 — Foundation, Manual-Approval CI/CD & Environment

- **Model / Effort:** `sonnet` / `medium`
- **Safety Lock:** `code_locked_to_ticket` (requires `active_ticket` + isolated feature branch/worktree; prod deploys LOCKED!)
- **Context Target:** < 35%
- **Use:** `obra/superpowers` (`using-git-worktrees`, `verification-before-completion`), platform skills (`cloudflare/skills` or `vercel-labs/agent-skills`), `gh` CLI, `Linear MCP`
- **Keep Out:** Product features from Story 1+, automatic production deploys!

## Steps

1. **Lock Active Ticket & Update Linear FIRST:**
   - Identify Story 0's Linear ID from `tasks.md` / Linear.
   - Run `.workflow/stage-check.sh set-ticket <STORY-0-ID> "Story 0: Foundation & CI/CD"`.
   - Move `<STORY-0-ID>` to **In Progress** via `Linear MCP`.
2. **Isolate in a Git Worktree / Branch:**
   - Use `obra/superpowers` `using-git-worktrees` to create branch `chore/<story-0-id>-foundation` (NEVER edit directly on `main`).
3. **Scaffold (New Project) OR Harden (Existing Project):**
   - **If `project_mode == "new"`:** Scaffold per `specs/<feature>/plan.md`: strict TypeScript/types, linter, formatter, unit/integration test runner, `.env.example`, platform config (`wrangler.jsonc` or `vercel.json`), and copy any approved visual assets from `docs/research/assets/` into `public/assets/`.
   - **If `project_mode == "existing"`:** Do NOT overwrite existing architecture; add only missing safety-net pieces specified in Story 0.
4. **Set Up GitHub Actions CI + Manual-Approval CD (NEVER Auto-Deploy!):**
   - Copy `.workflow/ci-templates/ci.yml` into `.github/workflows/ci.yml` and customize its install/lint/typecheck/test/build commands.
   - Based on `deploy_target` (`cloudflare` or `vercel`), copy the matching manual-approval deploy workflow into `.github/workflows/`:
     - Cloudflare: `.workflow/ci-templates/deploy-cloudflare.yml`
     - Vercel: `.workflow/ci-templates/deploy-vercel.yml`
   - **Explain in plain English to the user** how to finish the 2-minute GitHub setup (Settings -> Environments -> `production` -> enable **Required reviewers** + add Secrets like `CLOUDFLARE_API_TOKEN` or `VERCEL_TOKEN`) so **no push ever deploys to production without their explicit click/approval!**
5. **Update `CLAUDE.md` Section 7 & `AI_USAGE.md`:**
   - Fill in exact dev, typecheck, lint, test, E2E, and manual deploy commands in `CLAUDE.md` Section 7.
   - Log Stages 1–5 + Story 0 entries in `AI_USAGE.md`.
6. **Verify Everything Mechanically (`verification-before-completion`):**
   - Run lint, typecheck, test runner, and local build/dry-run; paste exact passing command output.
7. **Commit, PR & Merge Story 0 First:**
   - Make atomic commits, push, open PR via `gh pr create`, move `<STORY-0-ID>` to **In Review**, verify green GitHub Actions CI, and once user approves, merge via `gh pr merge --squash --delete-branch`, update `main`, remove worktree, and move `<STORY-0-ID>` to **Done**.

## Exit Gate (HARD STOP)
- Do NOT start Story 1 in this session!
- Tell the user to run `/advance`, `/clear`, and `/next` to begin the per-story loop (Stage 7).
