# Install and Use herdr (One Terminal, Many Claude Sessions)

**What:** herdr is a *terminal multiplexer*: one Terminal window split into several panes, each running its own program, that keeps running in the background even if you close the window.
**Why the project needs it:** The kit runs several Story Sessions (one Claude per Story) and autopilot lanes side by side. Inside herdr it opens each one in a new pane right beside your main session. Without herdr you have to open and manage those terminal tabs yourself, and closing a window kills the work.
**Time:** ~5 minutes · **Cost:** free

## Steps
1. Install it with Homebrew (if `brew` isn't installed, follow https://brew.sh first):
   ```bash
   brew install herdr
   ```
2. Go to your project folder and start herdr:
   ```bash
   cd ~/path/to/your-project
   herdr
   ```
   herdr starts (or reconnects to) your background session and shows one pane with a normal shell.
3. In that pane, start Claude Code as usual:
   ```bash
   claude
   ```
   herdr detects Claude automatically and shows its state (working / waiting for you) in its sidebar. This pane is your **main session**.
4. (Recommended, once) Let herdr bring Claude sessions back after a herdr restart:
   ```bash
   herdr integration install claude
   ```
   It adds a small hook to `~/.claude/settings.json` (and `~/.claude/hooks/herdr-agent-state.sh`) that tells herdr which Claude session runs in which pane. Undo with `herdr integration uninstall claude` (label may differ slightly).
5. Learn the basic keys. Every shortcut starts with the **prefix** **Ctrl+B**: press Ctrl+B, let go, then press the key.

   | Do this | Keys |
   |---|---|
   | Split side by side | Ctrl+B then `v` |
   | Split top/bottom | Ctrl+B then `-` |
   | Move to the pane left / down / up / right | Ctrl+B then `h` / `j` / `k` / `l` (or just click the pane) |
   | Make a pane full-screen and back | Ctrl+B then `z` |
   | Close the current pane | Ctrl+B then `x` |
   | New tab / next tab / previous tab | Ctrl+B then `c` / `n` / `p` |
   | **Detach** (leave everything running in the background) | Ctrl+B then `q`, or just close the Terminal window |
   | Come back later | run `herdr` again |
   | Show all keys | Ctrl+B then `?` |

   The mouse works too: click a pane to focus it and drag borders to resize.
6. How the kit uses it: when you run `/parallel` (or `.workflow/scripts/parallel.sh`) **from a pane inside herdr**, the kit opens the first Story Session in a new pane **to the right** of your main session and stacks the next ones **below it**. Each one is already running `claude /next` in that Story's own folder. `.workflow/scripts/autopilot-start.sh` opens one pane per autopilot lane the same way. You can watch them all at once and click into any of them.
7. To fully stop herdr **and everything running inside it** (only when nothing important is running): `herdr server stop`.

## Check it worked
- Inside a herdr pane run `echo "$HERDR_ENV"`. It prints `1`, which is how the kit knows it's inside herdr. In a normal terminal it prints an empty line.
- Ctrl+B then `v` splits the pane; Ctrl+B then `x` closes the new one.

## Send back to Claude
- Reply exactly: `done: herdr running, Claude is in a herdr pane`.
- Nothing secret is involved in this card.

## If something goes wrong
- **`herdr: command not found` after installing:** open a new Terminal window. If it still fails, run `brew doctor` and make sure Homebrew's folder is on your PATH.
- **Story Sessions print "Start … in a new terminal tab" instead of opening panes:** you ran `/parallel` from a Claude that is **not** inside herdr (`echo "$HERDR_ENV"` is empty). Quit Claude, run `herdr`, start `claude` in the herdr pane, and try again.
- **Ctrl+B does nothing or does something else:** you're running herdr inside tmux (which also uses Ctrl+B), or your terminal grabs the key. Run herdr in a plain terminal window.
- **Panes fail to open with an error:** update herdr with `brew upgrade herdr`, then quit and reopen it with Ctrl+B `q` and `herdr`.

Sources: https://herdr.dev/tui/docs/install/ · https://herdr.dev/tui/docs/quick-start/ · https://herdr.dev/tui/docs/config-reference/ · https://herdr.dev/tui/docs/agents/ · https://herdr.dev/tui/docs/integrations/ · https://herdr.dev/tui/docs/socket-api/
