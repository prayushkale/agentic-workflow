# Create a Vercel Access Token for GitHub Actions Deploys

**What:** A Vercel access token is a password-like key that lets GitHub Actions deploy your app to Vercel. The Org ID and Project ID tell Vercel which team and project the deploy belongs to.
**Why the project needs it:** The deploy workflow (`.github/workflows/deploy-vercel.yml`) runs on GitHub's computers, which can't use your Vercel login. Without these three values every deploy stops with "missing token" or "project not found".
**Time:** ~10 minutes · **Cost:** free (tokens cost nothing; Vercel's Hobby plan is free for personal, non-commercial projects)

> Before you start: create the `production` environment first ([github-production-environment.md](github-production-environment.md)), because the secrets go into it. Check the GitHub CLI is logged in with `gh auth status`. If it isn't, run `gh auth login`. Install the Vercel CLI with `npm i -g vercel` if `vercel --version` fails.

## Steps
1. Open https://vercel.com and log in (or sign up for free). In the **scope selector** at the top left of the dashboard, make sure your **personal account** is selected, not a team. Tokens are created from your personal account.
2. Open https://vercel.com/account/tokens (the **Account Tokens** page under your account **Settings**).
3. In the token name field, type `github-actions-<your-project>-deploy`. A clear name tells you later what the token is for.
4. Open the **Scope** dropdown and pick the **narrowest** option that still works:
   - **Best:** click the team that owns the project, then click **the project itself**. This makes a *project-scoped* token that can only touch this one project.
   - **If the project isn't created yet:** pick the team, then **All Projects** (team-scoped). Do this step again later to swap it for a project-scoped token.
   - Avoid **Full Account** unless nothing else appears. It can act on your personal account and **every** team you belong to.
5. Choose an **expiration** (pick about 1 year if offered, or the longest you're comfortable with) and put a reminder in your calendar to replace the token before then. Then click **Create**.
6. Vercel shows the token (it starts with `vcp_`) **only once**. Click the copy button. Don't paste it anywhere except the next step.
7. In Terminal, go to the project folder and run the command below. Paste the token at the prompt (the text stays hidden) and press Enter:
   ```bash
   gh secret set VERCEL_TOKEN --env production
   ```
8. Still in the project folder, connect the folder to your Vercel project:
   ```bash
   vercel link
   ```
   Answer the questions: confirm the folder, pick the **same team** you chose in step 4, and choose the existing project (or create it). This creates `.vercel/project.json`, which holds `orgId` and `projectId`. They are IDs, not passwords, but the kit still keeps them in GitHub secrets.
9. Send both IDs straight from that file into GitHub, without retyping them:
   ```bash
   python3 -c "import json;print(json.load(open('.vercel/project.json'))['orgId'],end='')" | gh secret set VERCEL_ORG_ID --env production
   python3 -c "import json;print(json.load(open('.vercel/project.json'))['projectId'],end='')" | gh secret set VERCEL_PROJECT_ID --env production
   ```
10. Stop Vercel deploying on every push, so that only the approved GitHub workflow deploys production: in the Vercel dashboard open your project → **Settings** → **Git**, and turn off automatic production deploys for `main` (or set an **Ignored Build Step**). Claude can tell you the exact option for your project (label may differ slightly).

## Check it worked
- Run `gh secret list --env production`. It shows only the **names** and update times: you should see `VERCEL_TOKEN`, `VERCEL_ORG_ID` and `VERCEL_PROJECT_ID`.
- Run `ls .vercel/project.json`. If the file exists, `vercel link` worked. Then run `git check-ignore .vercel`: it should print `.vercel`. If it prints nothing, tell Claude so it adds `.vercel/` to `.gitignore`.
- On https://vercel.com/account/tokens the new token appears in the list.

## Send back to Claude
- Reply exactly: `done: Vercel secrets set` (and say which scope you picked: project, team or full account).
- **Never paste the token into the chat.** It lives only in GitHub secrets (`gh secret set` prompts for it and stores it encrypted).

## If something goes wrong
- **`.vercel/project.json` doesn't exist after `vercel link`:** if you linked from a Git-connected repo, the CLI may save the link in `.vercel/repo.json` instead. Run `vercel link --yes` from the project folder, or ask Claude to read the IDs from `repo.json`.
- **A deploy fails with `403` / `invalidToken`:** the token expired, was deleted, or was copied incompletely. Create a new one (steps 2–7). `gh secret set` overwrites the old value.
- **A deploy fails because the project can't be found, or access is denied, with a project-scoped token:** the token's project doesn't match `VERCEL_PROJECT_ID`, or the team in step 4 differs from the one in `vercel link`. Redo step 4 with the right team and project, or use a team-scoped token (**All Projects**).
- **The Scope dropdown says the team needs two-factor authentication or SAML:** turn on two-factor authentication in your Vercel account settings first, then create the token.
- **`gh secret set ... --env production` says environment not found:** do [github-production-environment.md](github-production-environment.md) first. If your plan doesn't allow environments on this private repo, drop `--env production` and tell Claude.

Sources: https://vercel.com/docs/accounts/access-tokens · https://vercel.com/kb/guide/how-do-i-use-a-vercel-api-access-token · https://vercel.com/kb/guide/how-can-i-use-github-actions-with-vercel · https://vercel.com/docs/cli/project-linking · https://vercel.com/docs/git/external-pipelines · https://cli.github.com/manual/gh_secret_set
