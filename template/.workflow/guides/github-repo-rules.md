# Protect `main` with GitHub Repo Rules (Safe Self-Merge)

**What:** A *ruleset* is a set of GitHub rules on the `main` branch. Code only gets in through a pull request (PR, a proposed change) whose automated checks (CI, the `verify` job) passed, and nobody can rewrite or delete `main`. Two repo settings let a green PR merge itself and tidy up its branch.
**Why the project needs it:** Claude merges its own Story PRs. Without these rules, a mistake (or an overnight autopilot run) could push broken or untested code straight onto `main`, or erase its history.
**Time:** ~2 minutes if Claude does it, ~8 minutes by hand · **Cost:** free for **public** repos. **Private** repos need **GitHub Pro** (personal) or **GitHub Team** (organization) for rulesets and auto-merge.

> **What Claude does for you (Stage 6, after Story 0 is merged so CI exists):**
> - `gh repo edit --enable-auto-merge --delete-branch-on-merge`
> - Creates the ruleset "main protection" with `gh api .../rulesets` (exact JSON in `.workflow/stages/06-story-0-foundation.md`).
>
> You only need the click path below if Claude reports it couldn't (for example, the GitHub CLI isn't logged in as a repo admin).
>
> **On GitHub Free with a private repo** GitHub answers "Upgrade to GitHub Pro" (HTTP 403). The kit still works: `story.sh merge` waits for CI itself (`gh pr checks --watch`) and only merges when every check is green, and the kit's stage-gate hook still blocks commits on `main`. What you lose: GitHub itself won't stop a direct push or force-push to `main`. Claude logs this as a `limitation` in `docs/ASSUMPTIONS.md`.

## Steps
*Manual click path (only if Claude couldn't do it):*
1. Open `https://github.com/<you>/<repo>/settings/rules` (replace `<you>/<repo>`, for example `jane/todo-app`). Or open the repo → **Settings** tab (gear icon) → left sidebar **Rules** → **Rulesets**.
2. Click **New ruleset** → **New branch ruleset**.
3. **Ruleset Name:** type `main protection`.
4. **Enforcement status:** change it from **Disabled** to **Active**. A disabled ruleset does nothing.
5. **Bypass list:** leave it **empty**, so nobody (not even an admin or Claude's login) can skip the rules.
6. **Target branches:** click **Add target** → **Include default branch** (your default branch is `main`) (label may differ slightly).
7. Under **Branch rules**, set these and leave everything else unticked:
   - ✅ **Restrict deletions**: nobody can delete `main`.
   - ✅ **Block force pushes**: nobody can rewrite `main`'s history.
   - ✅ **Require a pull request before merging**: every change goes through a PR. Under it set **Required approvals** to **0**. You work alone and GitHub never lets you approve your own PR, so 1 would block every merge. The CI check below is the real gate (label may differ slightly).
   - ✅ **Require status checks to pass**: also tick **Require branches to be up to date before merging**. Then click **Add checks**, type `verify`, and click the `verify` result (the CI job from `.github/workflows/ci.yml`). It only appears after CI has run at least once (label may differ slightly).
8. Click **Create** at the bottom.
9. Open `https://github.com/<you>/<repo>/settings` (the **General** page) and scroll down to **Pull Requests**:
   - Tick **Allow auto-merge**: a PR merges on its own the moment all required checks pass.
   - Tick **Automatically delete head branches**: the Story branch is deleted after merge, so old branches don't pile up.
   These checkboxes save immediately.

## Check it worked
- Run in the project folder:
  ```bash
  gh api repos/{owner}/{repo}/rulesets --jq '.[] | "\(.name): \(.enforcement)"'
  gh api repos/{owner}/{repo} --jq '{allow_auto_merge, delete_branch_on_merge}'
  ```
  (`gh` fills in `{owner}/{repo}` for you.) You should see `main protection: active` and `"allow_auto_merge": true, "delete_branch_on_merge": true`.
- Test (optional): `git push origin HEAD:main` from a scratch commit should be **rejected** with a message about repository rules.

## Send back to Claude
- Reply exactly: `done: repo rules on` or `skipped: private repo on Free plan`.
- Nothing secret is involved in this card.

## If something goes wrong
- **"Upgrade to GitHub Pro" / 403, or Rulesets is missing / greyed out:** private repo on GitHub Free. Either upgrade (https://github.com/settings/billing), make the repo public, or skip. Claude falls back to waiting for `gh pr checks --watch` before merging.
- **`verify` doesn't appear under Add checks:** CI hasn't run yet, or the job is named differently. Open the repo's **Actions** tab and check that the "CI" workflow ran on a PR. The job ID in `.github/workflows/ci.yml` must stay `verify`.
- **Every PR is stuck on "Expected — Waiting for status to be reported":** the required check name doesn't match the job name exactly. Edit the ruleset and re-add the check by picking it from the list instead of typing it.
- **`gh api` says 404 or "Resource not accessible":** your `gh` login isn't an admin on the repo. Run `gh auth status` and log in with the account that owns the repo.

Sources: https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/about-rulesets · https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/creating-rulesets-for-a-repository · https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/available-rules-for-rulesets · https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/configuring-pull-request-merges/managing-auto-merge-for-pull-requests-in-your-repository · https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/configuring-pull-request-merges/managing-the-automatic-deletion-of-branches · https://github.com/github/docs/blob/main/data/reusables/gated-features/auto-merge.md
