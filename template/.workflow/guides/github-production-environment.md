# Create the GitHub `production` Environment (Deploys Need Your Click)

**What:** A GitHub environment called `production` is a named deploy target. It holds the deploy secrets and can make every deploy job wait until you click **Approve**.
**Why the project needs it:** The deploy workflows (`deploy-cloudflare.yml` / `deploy-vercel.yml`) say `environment: production`. Without it the deploy secrets have nowhere to live, and nothing forces a human click before your live site changes.
**Time:** ~5 minutes · **Cost:** free for **public** repos. For **private** repos it depends on your plan (see the box below).

> **Plan check (private repositories):**
> - **GitHub Free + private repo:** environments aren't available at all. Use repository secrets (`gh secret set NAME` without `--env`). Deploys still only start when you click **Run workflow** and type `DEPLOY`, and Claude never deploys without asking you in chat.
> - **GitHub Pro / Team + private repo:** you can create the environment and its secrets, but **Required reviewers only works on public repos** (or GitHub Enterprise). Do steps 1–4 and 9–10 and skip 5–8. Your safety gate is then the manual **Run workflow** + `DEPLOY` confirmation.
> - **Public repo (any plan) or GitHub Enterprise:** everything below works.
>
> Not sure which plan you have? Open https://github.com/settings/billing. Not sure if the repo is private? Run `gh repo view --json visibility`.

## Steps
1. Open `https://github.com/<you>/<repo>/settings/environments`. Replace `<you>/<repo>` with your repository, for example `jane/todo-app`. (Or open the repo, click the **Settings** tab with the gear icon at the top, then **Environments** in the left sidebar under "Code and automation".)
2. Click **New environment** at the top right.
3. In **Name**, type exactly `production` (all lowercase; the workflows look for this exact name).
4. Click **Configure environment**.
5. Under **Deployment protection rules**, tick **Required reviewers**.
6. In the search box that appears, type **your own GitHub username** and select it. One approval from you is enough to continue.
7. Leave **Prevent self-review** **unticked**. You both start the deploy and approve it, and with this ticked you could never approve your own deploys.
8. Click **Save protection rules**.
9. Under **Deployment branches and tags**, open the dropdown (it says **No restriction**), choose **Selected branches and tags**, click **Add deployment branch or tag rule**, keep **Branch** selected, type `main`, and click **Add rule**. Now only code that is already merged into `main` can be deployed (label may differ slightly).
10. Leave **Environment secrets** empty here. The token cards ([cloudflare-api-token.md](cloudflare-api-token.md) / [vercel-token.md](vercel-token.md)) add them from Terminal with `gh secret set NAME --env production`, which asks for the value without showing it.

## Check it worked
- In the project folder, run:
  ```bash
  gh api repos/{owner}/{repo}/environments/production --jq '.protection_rules[].type'
  ```
  (`gh` fills in `{owner}/{repo}` for you.) You should see `required_reviewers`, plus `branch_policy` if you did step 9. If it says `Not Found`, the environment doesn't exist.
- On the Environments page, `production` shows with "1 protection rule" (or more).

## Send back to Claude
- Reply exactly: `done: production environment created` and, if you skipped steps 5–8 because of your plan, add `(no required reviewers: plan)`.
- Nothing secret is created in this card.

## If something goes wrong
- **There's no "Environments" item in Settings, or "New environment" is missing:** the repo is private on GitHub Free, or you aren't an admin of the repo. Follow the plan box above. Claude will use repository secrets instead.
- **"Required reviewers" is missing or greyed out:** the repo is private and your plan is Free, Pro or Team. That's expected. Skip steps 5–8; the manual **Run workflow** + `DEPLOY` step is your gate.
- **A deploy job sits on "Waiting for review":** that's the gate working. Open the workflow run on the repo's **Actions** tab, click **Review deployments**, tick `production`, and click **Approve and deploy**.
- **You can't approve your own deploy:** **Prevent self-review** is ticked. Open the environment again, untick it, and click **Save protection rules**.

Sources: https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/manage-environments · https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments · https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/review-deployments · https://cli.github.com/manual/gh_secret_set
