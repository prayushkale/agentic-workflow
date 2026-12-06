# Prepare Your Mac for Overnight Autopilot

**What:** A one-time checklist so autopilot can build Stories unattended (for example overnight) without your Mac sleeping, a prompt blocking it, or a surprise bill.
**Why the project needs it:** Autopilot runs headless Claude sessions, so nobody is there to click a dialog. If the Mac sleeps, a trust prompt was never answered, Linear isn't logged in, or `ANTHROPIC_API_KEY` is set (which bills pay-per-use API credit instead of your Claude subscription), you wake up to nothing done or an unexpected charge.
**Time:** ~15 minutes the first time, ~1 minute after that · **Cost:** free. Autopilot uses your Claude subscription's usage limits and stops by itself when the weekly limit runs out. It never deploys and never starts paid compute.

## Steps
1. **Power:** plug the Mac into its charger and leave it plugged in. Autopilot starts `caffeinate` (a built-in macOS tool that stops the Mac sleeping) for as long as the lanes run, but that only fully works on power.
2. **Lid:** leave a laptop's **lid open**. The screen can go dark; that's fine. A closed lid puts the Mac to sleep unless it's in *closed-display mode*, which Apple says needs **power + an external display + an external keyboard and mouse/trackpad** connected.
3. **Trust the project once, interactively:** in Terminal, `cd` into the project and run `claude`. If Claude Code asks whether you trust the files in this folder, choose **Yes, proceed** (label may differ slightly). If it then asks to approve the project's MCP servers (from `.mcp.json`), approve them. Headless runs never show these prompts, so they must be answered now. Type `/exit` when done.
4. **Make sure `ANTHROPIC_API_KEY` is not set** (when it is, headless runs bill the API instead of your subscription):
   ```bash
   .workflow/scripts/check-env.sh
   ```
   If the output contains a `NOTE: ANTHROPIC_API_KEY is set` line, open `nano ~/.zshrc` (also check `~/.zprofile` and `~/.bashrc`), delete the `export ANTHROPIC_API_KEY=...` line, save (Ctrl+O, Enter, Ctrl+X), and open a **new** Terminal window. (Autopilot also unsets it for its own runs, but removing it is safer.) Inside Claude Code, `/status` shows which login is in use. It should be your Claude subscription.
5. **Linear connected:** run `claude mcp list` and check that `linear-server` shows **✓ Connected**. If not, do [linear-mcp.md](linear-mcp.md).
6. **GitHub CLI logged in:** run `gh auth status`. It must say "Logged in". If not, run `gh auth login`.
7. **(Optional) Phone alerts:** autopilot is silent overnight and only pushes to your phone when a Story gets **parked** (it needs you) and when it finishes. Set up ntfy using step 8 of [macos-notifications.md](macos-notifications.md) (install the ntfy app, subscribe to a hard-to-guess topic, `export WORKFLOW_NTFY_TOPIC=...` in `~/.zshrc`).
8. **Start it from inside herdr** (see [herdr.md](herdr.md)): open Terminal, `cd` into the project, run `herdr`, and in that pane run:
   ```bash
   .workflow/scripts/autopilot-start.sh --until 07:00
   ```
   (`--until` is optional; `--max-stories N` and `--lanes N` also work.) It runs a preflight list first. Every line must show ✓: main branch checked out with no uncommitted changes, GitHub repo exists, `gh` logged in, Story 0 merged, a backlog exists, and you're inside herdr. Then it opens one pane per lane beside the current one.
9. **Stop it:** in your main Claude session type `/autopilot off`, or in any terminal in the project run `touch .workflow/STOP`. Each lane finishes the Story it's on and then stops. The last lane writes the morning report to `docs/autopilot/<date>.md`. To stop **immediately**, press Ctrl+C in each lane pane (the interrupted Story stays parked on its branch).

## Check it worked
- The preflight in step 8 shows only ✓ lines and ends with "Lanes are running in the panes beside this one."
- While lanes run, `pmset -g assertions | grep -i caffeinate` shows `caffeinate` holding the Mac awake.
- In the morning: `docs/autopilot/<date>.md` exists, and `/autopilot status` lists merged and parked Stories.

## Send back to Claude
- Reply exactly: `done: autopilot prep complete` before the first run (or name the step that failed).
- Never paste any key into the chat. If step 4 found `ANTHROPIC_API_KEY`, just say "removed ANTHROPIC_API_KEY". Don't share its value.

## If something goes wrong
- **Nothing happened overnight and the Mac was asleep:** it wasn't on power, or the lid was closed without an external display, keyboard and mouse. Plug in, keep the lid open, and start again.
- **The lane logs show a trust or "Pending approval" problem, or Linear tools are missing:** step 3 or 5 wasn't done in **this** project folder. Run `claude` there once, accept the prompts, then check `claude mcp list`.
- **Preflight says "main checkout has no uncommitted changes" ✗:** commit or stash your changes (or ask Claude to), then rerun the start command.
- **The morning report says "weekly usage limit reached":** your Claude plan's limit ran out. Autopilot stopped safely. Resume after the limit resets, or run fewer lanes (`--lanes 1`).

Sources: https://support.apple.com/en-us/102555 · https://support.apple.com/en-bw/HT201834 · https://code.claude.com/docs/en/headless · https://code.claude.com/docs/en/mcp · https://code.claude.com/docs/en/settings-reference · https://code.claude.com/docs/en/troubleshoot-install · https://docs.ntfy.sh/
