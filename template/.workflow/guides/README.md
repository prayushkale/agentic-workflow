# Human Action Cards

A **Human Action Card** is a step-by-step guide for something only you, the human, can do: create a token, log in to a website, click a setting. Claude never just says "create a Cloudflare token" and drops a link. It hands you one of these cards. Every card assumes you have never used the service before. It tells you exactly which page to open, which button to click, what to name things, which permissions to tick and why, how to check it worked, and what to reply. Secrets never go into the chat: the cards store them with `gh secret set NAME` (which asks for the value at a hidden prompt) or as a line in `~/.zshrc` / `~/.env.vm`, and you check them with `.workflow/scripts/check-env.sh`, which prints only `set` / `not set`. When a task has no card yet, Claude writes a new one using the blank template below and saves it here.

## Blank card template

```markdown
# <Title>

**What:** one sentence.
**Why the project needs it:** 1–2 plain-English sentences (what breaks without it).
**Time:** ~N minutes · **Cost:** free / paid note

## Steps
1. Open <exact URL>.
2. Click **<exact button/menu label>** (where it is on the page).
...  (every click, every field value to choose, what to name things, which permissions/scopes to tick and why each is needed — least privilege)

## Check it worked
- an exact command or visible sign (commands must NEVER print the secret value; e.g. `.workflow/scripts/check-env.sh` prints only "set / not set")

## Send back to Claude
- exactly what to reply (e.g. "done" — NEVER paste the token into chat; say where to store it instead: GitHub repo secret via `gh secret set NAME` which prompts for the value, or an env var in ~/.zshrc / ~/.env.vm)

## If something goes wrong
- 2–4 common failures and fixes

Sources: <official doc URLs>
```

Rules for writing a card: verify every URL and button label against the service's current official docs, write "(label may differ slightly)" when you can't confirm one, and list the sources at the bottom.

## Index

| Card | When you need it | Time | Cost |
|---|---|---|---|
| [cloudflare-api-token.md](cloudflare-api-token.md) | Deploying to Cloudflare Workers/Pages from GitHub Actions (`CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`) | ~10 min | free |
| [vercel-token.md](vercel-token.md) | Deploying to Vercel from GitHub Actions (`VERCEL_TOKEN`, `VERCEL_ORG_ID`, `VERCEL_PROJECT_ID`) | ~10 min | free |
| [github-production-environment.md](github-production-environment.md) | A `production` environment so every deploy waits for your approval click | ~5 min | free (public); plan limits on private repos |
| [github-repo-rules.md](github-repo-rules.md) | Protecting `main` (PR + green CI required) and turning on auto-merge, Stage 6 | ~2–8 min | free (public); GitHub Pro/Team for private |
| [modal-setup.md](modal-setup.md) | GPU work (ML, Blender, video, batch) via Modal | ~5 min | $30/month free credit, then per second |
| [agent37-api-key.md](agent37-api-key.md) | Docker / Linux VM / Android emulator / heavy builds via Agent 37 | ~5 min | prepaid, cents per hour |
| [linear-mcp.md](linear-mcp.md) | Connecting Claude Code to your Linear board (Stage 0 onward) | ~5 min | free |
| [macos-notifications.md](macos-notifications.md) | Making the kit's banners, sounds and optional phone push (ntfy) work | ~5 min | free |
| [herdr.md](herdr.md) | Running several Story Sessions / autopilot lanes in side-by-side panes | ~5 min | free |
| [overnight-autopilot.md](overnight-autopilot.md) | One-time Mac prep before leaving autopilot running unattended | ~15 min | free (uses your Claude subscription) |
