# Create an Agent 37 API Key (Remote Linux VMs)

**What:** Agent 37 rents small Linux computers (sandboxes and full VMs, including Docker and Android emulators) in the cloud. An API key is the password-like key the kit's script uses to start and delete them for you.
**Why the project needs it:** When a Story needs Docker, a real Linux machine, an Android emulator or a long heavy build, `.workflow/scripts/agent37-run.py` runs it on Agent 37. Without the key it fails, and that work can't be done on your Mac.
**Time:** ~5 minutes · **Cost:** prepaid wallet, metered per minute only while a machine runs. The default machine (2 vCPU / 4 GB) costs about $4.76/month if left on 24/7, which is under 1 cent per hour. `vm` type costs 2.5× that and `performance` 4×. You get a one-time $5 credit when you add a card. The kit deletes every machine when the job ends, and autopilot never starts paid compute.

## Steps
1. Open https://www.agent37.com/dashboard/cloud/api-keys and sign in (or sign up).
2. Click the button to create a new API key (for example **Create API key**) (label may differ slightly).
3. If it asks for a name, type `workflow-<your-mac-or-vm-name>`, for example `workflow-macbook`. One key per machine lets you revoke one without breaking the others.
4. The key appears once and starts with `sk_live_`. Click copy. Paste it only in the next step.
5. Store it on **your Mac**: open your shell settings file in a plain-text editor:
   ```bash
   nano ~/.zshrc
   ```
   Use the arrow keys to go to the bottom and add this line, pasting your key between the quotes:
   ```bash
   export AGENT37_API_KEY="sk_live_PASTE_HERE"
   ```
   Save with **Ctrl+O**, press **Enter**, then exit with **Ctrl+X**. Load it into the current window with `source ~/.zshrc` (new Terminal windows load it automatically). Don't use TextEdit: it can swap in "smart quotes", which break the line.
6. **Or, on a Linux VM**, put it in `~/.env.vm` instead: run `nano ~/.env.vm`, add the line `AGENT37_API_KEY="sk_live_PASTE_HERE"`, save (Ctrl+O, Enter, Ctrl+X), then run `chmod 600 ~/.env.vm` so only you can read the file. The kit's scripts load `~/.env.vm` automatically.
7. Add funds (only when Claude says a task needs it): open https://www.agent37.com/dashboard/cloud/billing and click **Add funds**. Top-ups start at $5. **Automatic top-up switches on after your first top-up.** Turn it off on the same page if you want a hard spending limit.

## Check it worked
- In a **new** Terminal window, from the project folder: `.workflow/scripts/check-env.sh AGENT37_API_KEY` prints `set` (never the value).
- Then `python3 .workflow/scripts/agent37-run.py --check` prints `[agent37] Auth OK. Existing instances: 0`. It creates nothing and costs nothing.

## Send back to Claude
- Reply exactly: `done: Agent 37 key set`.
- **Never paste the key into the chat.** It lives only in `~/.zshrc` (Mac) or `~/.env.vm` (VM), both outside the project, so it can't be committed to git.

## If something goes wrong
- **`check-env.sh` still says `not set`:** the Terminal window was opened before you edited `~/.zshrc`. Open a new window or run `source ~/.zshrc`. Also check the line starts with `export` and has no spaces around `=`.
- **`--check` says 401 / unauthorized:** the key was copied incompletely or revoked. Create a new one (steps 1–4) and replace the old line.
- **Jobs fail with a payment / suspended error:** the wallet is empty. Top up at https://www.agent37.com/dashboard/cloud/billing. Suspended machines come back after a top-up.
- **`--check` lists instances you don't recognise:** a job was interrupted before cleanup. Tell Claude. It deletes them, because stopped machines still bill for disk.

Sources: https://www.agent37.com/docs/quickstart.md · https://www.agent37.com/docs/agents-api/billing.md · https://www.agent37.com/docs/llms.txt
