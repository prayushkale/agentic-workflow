# Stage 6: Story 0 — Foundation, CI/CD, Repo Rules & Preview

- **Model / Effort:** `sonnet` / `medium`
- **Safety Lock:** `code_locked_to_ticket` (code only on a story branch in its worktree; prod deploys LOCKED; no commits on local main)
- **Context Target:** < 35%
- **Use:** `obra/superpowers` (`verification-before-completion`), platform skills (`cloudflare/skills` or `vercel-labs/agent-skills`), `gh` CLI, `Linear MCP`
- **Keep Out:** Product features from Story 1+, automatic production deploys!

## A. In the main session (branch `main`)
1. Story 0 is the first story in `.workflow/backlog.json` (Wave 1). Open its Story Session: `/parallel` (runs `.workflow/scripts/parallel.sh 1`: worktree `.claude/worktrees/<STORY-0-ID>`, branch `feat/<id>-foundation`, preview port, herdr pane running `/next`).
   - Alternatively build it in this session: `.workflow/scripts/story.sh start <STORY-0-ID> foundation`, then `cd` into the printed worktree and continue with Part B there.
2. When Story 0 is merged: `.workflow/scripts/story.sh cleanup <STORY-0-ID>`, then tell the user to run `/advance` (→ Stage 7, the Story Loop), `/clear`, `/next`.

## B. In the Story 0 Story Session (its worktree)
1. Linear: `<STORY-0-ID>` → **In Progress**, label `agent: claude`.
2. **Scaffold (new) or harden (existing):**
   - New: scaffold per `specs/<feature>/plan.md` (strict types, linter, formatter, test runner, `.env.example`, platform config), the shared app shell/layout and the hot spots `tasks.md` assigned to Story 0, and copy approved assets from `docs/research/assets/` into `public/assets/`.
   - Existing: add only the missing safety-net pieces; don't rewrite architecture.
   - The dev server must accept a port (e.g. `npm run dev -- --port <port>`): every Story Session previews on its own port.
3. **CI + manual-approval CD (never auto-deploy):**
   - `.workflow/ci-templates/ci.yml` → `.github/workflows/ci.yml` (keep the job id `verify`: the repo rules below require it), adjusted install/lint/typecheck/test/build commands.
   - The matching deploy workflow for `deploy_target` (`deploy-cloudflare.yml` / `deploy-vercel.yml`).
   - Human Action Cards (from `.workflow/guides/`): `github-production-environment.md`, plus `cloudflare-api-token.md` or `vercel-token.md`. Never ask for a token in chat; secrets go in with `gh secret set NAME --env production` (it prompts for the value).
4. **`CLAUDE.md` §8 commands** (dev with port, typecheck, lint, test, E2E, deploy) and `AI_USAGE.md` entries for Stages 1–5 + Story 0.
5. **Verify** (`verification-before-completion`): lint, typecheck, tests, build; paste fresh output. Start the dev server on the story's port and show `http://localhost:<port>`.
6. **Commit, PR, merge:** atomic commits on the story branch, `gh pr create` (body per Stage 10), Linear → **In Review**, then `.workflow/scripts/story.sh merge --test-cmd "<test cmd>"` (waits for green CI; ask the user before merging this first PR).
7. **Repo rules for safe self-merge (after Story 0 is merged, so CI exists):**
   - `gh repo edit --enable-auto-merge --delete-branch-on-merge`
   - Ruleset on `main`: require a pull request (0 approvals), require status check `verify` (branch up to date), block force pushes, restrict deletions, no bypass:
     ```bash
     gh api repos/{owner}/{repo}/rulesets -X POST --input - <<'JSON'
     {"name":"main protection","target":"branch","enforcement":"active",
      "conditions":{"ref_name":{"include":["~DEFAULT_BRANCH"],"exclude":[]}},
      "rules":[{"type":"deletion"},{"type":"non_fast_forward"},
       {"type":"pull_request","parameters":{"required_approving_review_count":0,"dismiss_stale_reviews_on_push":false,"require_code_owner_review":false,"require_last_push_approval":false,"required_review_thread_resolution":false}},
       {"type":"required_status_checks","parameters":{"strict_required_status_checks_policy":true,"required_status_checks":[{"context":"verify"}]}}]}
     JSON
     ```
   - If GitHub answers 403 / "Upgrade to GitHub Pro" (rulesets and auto-merge on private repos need a paid plan): explain in plain English, log it as a `limitation` in `docs/ASSUMPTIONS.md`, and continue. `story.sh merge` then waits for CI itself before merging, and the stage-gate hook still prevents commits on main. Offer `.workflow/guides/github-repo-rules.md`.
8. Linear → **Done** with the PR link. Tell the user to close this pane; the main session runs Part A step 2.

## Exit Gate (HARD STOP)
- Do NOT start Story 1 here. Show the merged PR, CI status, preview URL, and whether repo rules were applied.
