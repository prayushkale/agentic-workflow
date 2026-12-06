# Connect Modal (Cloud GPUs) to This Machine

**What:** Modal is a cloud service that rents GPUs (graphics cards for AI, video and 3D work) and big CPUs by the second. Setup saves a Modal *token* (a login key) on your computer so the kit's scripts can start and stop that hardware for you.
**Why the project needs it:** When a Story needs a GPU (ML models, Blender, video, big batch jobs), `.workflow/scripts/modal-run.py` sends the work to Modal. Without a token it stops with "Modal credentials not found", and the work can't run on a Mac without an NVIDIA GPU.
**Time:** ~5 minutes on a Mac, +5 minutes per Linux VM · **Cost:** Modal's free **Starter** plan includes **$30 of compute credit every month**. After that it's pay per second, roughly: CPU ≈ $0.05 per core-hour, T4 GPU ≈ $0.54/hour, A10 ≈ $0.99/hour, A100 80 GB ≈ $2.69/hour, H100 ≈ $4.29/hour (check https://modal.com/pricing for current prices). The kit always shuts machines down when a job ends, and autopilot never starts paid compute.

## Steps
**A. On your Mac (browser login, the easy way)**
1. Open Terminal. Check you have `uv` (a Python tool runner) by running `uv --version`. If it says "command not found", install it with `brew install uv`.
2. Run:
   ```bash
   uvx modal setup
   ```
   This downloads the Modal tool temporarily and opens your web browser.
3. In the browser, sign in to Modal (or click **Sign up** and use GitHub or Google; it's free). When Modal asks to authorize the new token for your terminal, click the confirm button (label may differ slightly).
4. Go back to Terminal. It should say the token was verified and saved. It's stored in `~/.modal.toml` in your home folder, and nothing goes into the project.
5. (Recommended) Set a spending cap: open https://modal.com/settings, find **Usage & Billing** / **Budget**, and set a monthly workspace budget, for example $30 if you only want the free credits (label may differ slightly).

**B. On a headless Linux VM (no browser) — only if Claude asks**
6. On your Mac, open https://modal.com/settings/tokens (your workspace's **API Tokens** page).
7. Click **New Token** (label may differ slightly). Name it after the machine, for example `vm-builder-1`, so you can revoke just that one later.
8. Modal shows a **Token ID** (starts with `ak-`) and a **Token Secret** (starts with `as-`). The secret is shown **only once**, so keep the page open.
9. On the VM, run the command below. Paste only the Token ID into the command. The `-` makes Modal ask for the secret at a hidden prompt, so it never lands in your shell history:
   ```bash
   uvx modal token set --token-id ak-PASTE_ID_HERE --token-secret -
   ```
   Paste the secret at the prompt and press Enter. (Alternative: open `~/.env.vm` in an editor with `nano ~/.env.vm`, fill in `MODAL_TOKEN_ID=` and `MODAL_TOKEN_SECRET=`, save with Ctrl+O, Enter, Ctrl+X, then run `chmod 600 ~/.env.vm`.)

## Check it worked
- From the project folder run:
  ```bash
  uv run --with modal .workflow/scripts/modal-run.py --check
  ```
  It should print `[modal] Auth OK (verified cleanly; no deployed app created).` It never prints the secret.
- `.workflow/scripts/check-env.sh MODAL_TOKEN_ID` prints `set` (it also counts `~/.modal.toml`).

## Send back to Claude
- Reply exactly: `done: Modal connected` (add `on the VM too` if you did part B).
- **Never paste the Token ID/Secret into the chat.** They belong in `~/.modal.toml` (via `modal setup` / `modal token set`) or in `~/.env.vm` on a VM.

## If something goes wrong
- **The browser never opens during `uvx modal setup`:** copy the link Terminal prints and open it yourself in the browser, then confirm there.
- **`--check` says "Modal credentials not found":** setup didn't finish, or you ran it as a different user. Run `uvx modal setup` again (Mac) or step 9 again (VM).
- **"Token is invalid / revoked":** someone deleted the token at https://modal.com/settings/tokens. Create a new one (part B) or rerun `uvx modal setup`.
- **Jobs stop with a billing or budget error:** the free $30 is used up or your budget cap was hit. Add a payment method or raise the budget in https://modal.com/settings, or tell Claude to run the job locally instead.

Sources: https://modal.com/docs/guide/getting-started · https://modal.com/docs/sdk/py/latest/config · https://modal.com/docs/guide/trigger-deployed-functions · https://modal.com/pricing
