# Create a Cloudflare API Token for GitHub Actions Deploys

**What:** A Cloudflare API token is a password-like key that lets GitHub Actions upload your app to Cloudflare Workers or Pages for you. You also copy your Cloudflare Account ID, which tells GitHub which Cloudflare account to deploy into.
**Why the project needs it:** The deploy workflow (`.github/workflows/deploy-cloudflare.yml`) runs on GitHub's computers, not yours, so it can't use your Cloudflare login. Without the token and Account ID every deploy fails with an authentication error.
**Time:** ~10 minutes · **Cost:** free (API tokens cost nothing; Workers/Pages have a free plan)

> Before you start: create the `production` environment first ([github-production-environment.md](github-production-environment.md)), because the secrets below go into it. You also need the GitHub CLI logged in: run `gh auth status` in Terminal. If it says you're not logged in, run `gh auth login` and follow the prompts.

## Steps
1. Open https://dash.cloudflare.com/profile/api-tokens and log in. If you don't have an account yet, click **Sign up** and create one for free, then open the link again.
2. Click the blue **Create Token** button near the top of the page.
3. Under **API token templates**, find the row **Edit Cloudflare Workers** and click **Use template** on the right of that row.
4. At the top of the next page, click the pencil icon next to the token name and rename it to `github-actions-<your-project>-deploy`. A clear name tells you later what the token is for, so you can delete the right one (label may differ slightly).
5. Look at the **Permissions** list. The template already ticks the permissions a Workers deploy needs. Leave them as they are:
   - *Account · Workers Scripts · Edit*: upload your Worker code. This is the main one.
   - *Account · Workers KV Storage · Edit* and *Account · Workers R2 Storage · Edit*: create or update the KV and R2 storage your app declares in `wrangler.toml` / `wrangler.jsonc`.
   - *Account · Workers Tail · Read*: read live logs when a deploy needs debugging.
   - *Account · Account Settings · Read*: look up your account details during deploy.
   - *Zone · Workers Routes · Edit*: attach your Worker to a URL on your own domain (for example `example.com/*`).
   - *User · User Details · Read* and *User · Memberships · Read*: let Wrangler (Cloudflare's deploy tool) check who the token belongs to.
6. **Only if the app is a Cloudflare Pages site** (Claude will tell you): click **+ Add more** under Permissions and pick **Account** → **Cloudflare Pages** → **Edit**. The Workers template doesn't include Pages, and a Pages deploy fails without it. If the app is a Worker, skip this step and add nothing else, because each extra permission is something a leaked token could misuse.
7. Under **Account Resources**, leave the first box on **Include** and pick **your account name** in the second box. Do **not** pick "All accounts". This limits the token to the one account you deploy to.
8. Under **Zone Resources** (a "zone" is a domain you have added to Cloudflare, like `example.com`):
   - If the app uses your own domain: pick **Include** → **Specific zone** → your domain.
   - If the app only uses the free `*.workers.dev` / `*.pages.dev` address: pick **Include** → **All zones from an account** → your account. (label may differ slightly)
9. Leave **Client IP Address Filtering** empty. GitHub's machines change IP address on every run, so a filter would break deploys.
10. Under **TTL**, set an end date about **1 year** from today and put a reminder in your calendar to make a new token before then. A token that expires limits the damage if it ever leaks (label may differ slightly).
11. Click **Continue to summary** at the bottom. Check the summary shows your account (and your domain, if you picked one), then click **Create Token**.
12. Cloudflare shows the token **only once**. Click the **Copy** button next to it. Do not paste it anywhere except the next step. Keep this browser tab open until step 13 is done.
13. In Terminal, go to the project folder and run the command below. It asks for the value, so you paste the token at the prompt (the text stays hidden) and press Enter:
    ```bash
    gh secret set CLOUDFLARE_API_TOKEN --env production
    ```
14. Now get your Account ID. Open https://dash.cloudflare.com, click **Workers & Pages** in the left sidebar, find the **Account Details** section on the right, and click the copy icon next to **Account ID**. (Shortcut: press Cmd+K anywhere in the dashboard, type `Copy account ID`, and press Enter.)
15. Back in Terminal, run the command below and paste the Account ID at the prompt:
    ```bash
    gh secret set CLOUDFLARE_ACCOUNT_ID --env production
    ```

## Check it worked
- Run `gh secret list --env production`. It lists the secret **names** and when they were updated, never the values. You should see `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID`.
- On https://dash.cloudflare.com/profile/api-tokens your new token shows in the list with status **Active**.

## Send back to Claude
- Reply exactly: `done: Cloudflare secrets set` (or tell Claude which step failed).
- **Never paste the token or Account ID into the chat.** They belong only in GitHub secrets via `gh secret set`, which keeps them encrypted.

## If something goes wrong
- **`gh secret set` says the environment was not found (HTTP 404):** the `production` environment doesn't exist yet, or your plan doesn't allow environments on a private repository. Do [github-production-environment.md](github-production-environment.md) first. If your plan doesn't support it, run the commands **without** `--env production` (that makes a normal repository secret) and tell Claude so it adjusts the deploy workflow.
- **The deploy fails with "Authentication error [code: 10000]" or "not authorized":** the token is scoped to the wrong account or zone, or it's missing the Pages permission. Open the API tokens page, click the **⋯** menu on the token → **Edit**, fix the Account/Zone Resources or add **Cloudflare Pages · Edit**, and save. The secret stays the same (label may differ slightly).
- **You closed the page before copying the token:** you can't view it again. In the token's **⋯** menu choose **Roll** to generate a new value (or delete it and create a new one), then repeat step 13 (label may differ slightly).
- **You see a "Global API Key" somewhere:** don't use it. It has full power over your whole account. Only use the scoped token from this card.

Sources: https://developers.cloudflare.com/fundamentals/api/get-started/create-token/ · https://developers.cloudflare.com/fundamentals/api/reference/template/ · https://developers.cloudflare.com/workers/ci-cd/external-cicd/github-actions/ · https://developers.cloudflare.com/pages/how-to/use-direct-upload-with-continuous-integration/ · https://developers.cloudflare.com/fundamentals/account/find-account-and-zone-ids/ · https://cli.github.com/manual/gh_secret_set
