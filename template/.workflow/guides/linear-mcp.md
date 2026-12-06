# Connect Linear to Claude Code (Linear MCP)

**What:** Linear is the to-do board where every Story and Bug of this project is tracked. The Linear *MCP server* is a connector that lets Claude Code read and update that board for you after you log in once in the browser.
**Why the project needs it:** The workflow is "Linear first": Claude creates Stories, moves them through In Progress / In Review / Done, and posts preview links there. Without the connector Claude can't do any of this, and Stage 0 and autopilot stop.
**Time:** ~5 minutes · **Cost:** free (Linear's Free plan is enough; the connector itself costs nothing)

## Steps
1. If you don't have Linear yet, open https://linear.app, click **Sign up**, and create a workspace (your company or your own name). Linear creates a first *team* for you; a team is a group with its own board and ticket prefix, like `ENG-12`.
2. Open Terminal and run (from any folder):
   ```bash
   claude mcp add --transport http linear-server https://mcp.linear.app/mcp
   ```
   This registers the connector for **this project only**. To have Linear in every project on this Mac, add `--scope user` before `linear-server` instead.
3. Start Claude Code in the project folder: `claude`.
4. Type `/mcp` and press Enter. Use the arrow keys to pick **linear-server**, then choose **Authenticate** (label may differ slightly).
5. Your browser opens Linear's consent page. Check the workspace name at the top is the right one, then choose which **teams** Claude can see: all teams, or only the team for this project (safer). Keep the default **read and write** access, because Claude needs to create and update tickets. Click the approve button (label may differ slightly).
6. Go back to Terminal. Claude Code shows that linear-server is connected. Press Esc to close the `/mcp` menu.
7. Tell Claude which **team** and **project** to use when it asks, for example `Team: Engineering, Project: Todo App`. If the project doesn't exist yet, Claude can create it, or you can create it in Linear: left sidebar → **Projects** → **New project** (label may differ slightly).

## Check it worked
- In Terminal: `claude mcp list`. The `linear-server` line ends with **✓ Connected**.
- In Claude Code, ask: `list my Linear teams`. Claude should answer with your team names.

## Send back to Claude
- Reply exactly: `done: Linear connected, team <TeamName>, project <ProjectName>`.
- There's no secret to send. The login stays inside Claude Code. If you ever create a Linear **API key** instead, never paste it into the chat.

## If something goes wrong
- **"Internal server error" or the login loops:** clear the saved login and retry. In Terminal run `rm -rf ~/.mcp-auth`, then `/mcp` → linear-server → Authenticate again. Updating Node.js (`brew upgrade node`) can also help.
- **It worked before but now says unauthorized / `invalid_token`:** logins refresh about every 25 days. Run `/mcp` → linear-server → Authenticate again.
- **Claude sees the wrong workspace or is missing a team:** in `/mcp` → linear-server, choose **Clear authentication** (label may differ slightly), then Authenticate again, picking the right workspace and ticking the team.
- **`claude mcp list` shows "Pending approval" instead of Connected:** the server came from the project's `.mcp.json`. Run `claude` in the project, accept the trust prompt, and approve the server when asked.

Sources: https://linear.app/docs/mcp · https://code.claude.com/docs/en/mcp · https://code.claude.com/docs/en/mcp-quickstart
