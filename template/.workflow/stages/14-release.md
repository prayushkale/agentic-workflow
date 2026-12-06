# Stage 14: Final Release Gate (E2E, Security Audit & Manual-Confirm Deploy)

- **Model / Effort:** `sonnet` / `high` *(or `opus` for security review)*
- **Safety Lock:** `release` (production deploy STILL requires explicit human confirmation in chat!)
- **Context Target:** < 35%
- **Use:** `Playwright CLI`, `/autoresearch:security`, platform deploy skills (`cloudflare/skills` or Vercel CLI), `gh` CLI (manual GitHub Actions deploy), `Claude in Chrome`, `Linear MCP`

## Steps

1. **Confirm All Linear Stories Are Done:**
   - Verify local `main` is up to date (`git pull --ff-only`), clean, and that `.workflow/scripts/story.sh list` shows every story `done` and Linear agrees. Parked stories must be resolved or explicitly deferred (log the deferral in `docs/ASSUMPTIONS.md`).
   - Release edits (README, AI_USAGE, E2E tests) are made on a branch: `git switch -c chore/release-<date>` (main is protected).
2. **End-to-End Playwright Verification:**
   - Run Playwright CLI E2E tests against the production build / local preview covering every core user journey in `spec.md`.
   - Paste exact passing output.
3. **Full-Repo Security Audit (`/autoresearch:security`):**
   - Audit API/Worker endpoints, HTTP security headers, input sanitization, CORS, dependency vulnerabilities, and secrets scan.
   - Present any findings in plain English and resolve all Critical/High issues before asking to deploy.
4. **EXPLICIT HUMAN CONFIRMATION GATE BEFORE DEPLOY (NEVER Auto-Deploy!):**
   - Summarize test results, security verdict, and target environment (`cloudflare`, `vercel`, and/or `modal` GPU backend endpoints if used).
   - **STOP and explicitly ask the user:**
     > *"All E2E tests and security checks are green. Do you confirm deploying commit `<sha>` to production now? (Option A: trigger GitHub Actions manual deploy workflow with your Environment approval, or Option B: deploy directly via CLI — including `modal deploy` if the app uses Modal GPU endpoints.)"*
   - **Wait for explicit "yes" confirmation** before triggering `gh workflow run deploy-*.yml`, `wrangler deploy`, `vercel --prod`, or `modal deploy`!
5. **Post-Deploy Live Smoke Test:**
   - Immediately print the **live production URL**.
   - Inspect it via `Claude in Chrome` (or headless Playwright on VM): verify zero console/network errors, mobile & desktop layouts, domain citations, and disclaimers.
6. **Finalize Documentation & Linear:**
   - Complete `README.md` (overview, setup, architecture, manual CI/CD deploy guide, links to `docs/research/INDEX.md`).
   - Complete `AI_USAGE.md` with a final stage-by-stage reflection.
   - Commit finalized docs on the release branch, open a PR and merge it after CI (`gh pr merge --squash --auto`), then `git switch main && git pull --ff-only`. Post the live production URL to the Linear Project summary.
   - Suggest `/workflow-retro` to capture what to improve in the workflow kit itself.

## Exit Gate (HARD STOP)
- Share the live URL, E2E summary, and security audit summary.
- Tell the user: *"Release complete! Run `/advance` to enter Maintenance Mode. Whenever you push future changes, GitHub CI checks them automatically and production deploys ONLY when you manually trigger/approve them. For any post-build issues, open a fresh session and run `/bug <what you noticed>`; for new UI/spec changes, run `/revisit <stage> \"<reason>\"`."*
