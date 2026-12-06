# Workflow kit improvements: feasibility research (2026-12-06)

Scope: ten questions about extending the agentic-workflow kit (`install.sh`, `template/.claude/*`, `template/.workflow/*`).
Every claim cites a primary source. Each item is marked **Confirmed** when the source states it, **Inference** when it is my reading of a source and not stated there, and **Not found** when no source covers it.

Claude Code docs were read from the `.md` versions of `https://code.claude.com/docs/en/<page>` on 2026-12-06. Version numbers below (for example v2.1.2xx) come from those pages.

---

## 1. herdr panes, agent-team split panes, and panes for subagents

### 1a. What herdr is (Confirmed)

- The canonical repository is `herdrdev/herdr` (`github.com/ogulcancelik/herdr` redirects there with a 301). It has about 54k stars, the Apache-2.0 license, and was last pushed 2026-12-05. Its tagline is "the runtime your coding agents live on". Sources: https://github.com/herdrdev/herdr (GitHub API `repos/herdrdev/herdr`), https://raw.githubusercontent.com/ogulcancelik/herdr/master/README.md
- It is a single Rust binary that runs inside your existing terminal. A background server keeps the terminals running, so you can detach and reattach (`ctrl+b q` detaches, `herdr` reattaches). It supports tmux-style prefix keys plus mouse click, drag, and split. Install with `brew install herdr` or `curl -fsSL https://herdr.dev/install.sh | sh`. Source: README above.
- Claude Code is a supported agent. herdr marks each pane `working`, `blocked`, `idle`, or `done` and notifies you when an agent needs an answer. For Claude Code it gets that state from **screen detection**, not from hooks. Source: https://herdr.dev/docs/integrations/
- `herdr integration install claude` writes `hooks/herdr-agent-state.sh` into `~/.claude` (or `$CLAUDE_CONFIG_DIR`) and adds a `SessionStart` hook. The hook only reports the session identity so herdr can resume the session after a server restart. Start Claude inside herdr with `herdr claude`. Sources: https://herdr.dev/docs/integrations/, https://herdr.dev/docs/agent-skill/

### 1b. Layout model and CLI (Confirmed)

- The hierarchy is workspace → tab → pane. A tab is "a layout inside a workspace", and a pane is "a real terminal" that "can be split right or down". You can drag split borders. Source: https://herdr.dev/tui/docs/concepts/
- Panes are created only by splitting. The agent skill's command for a new pane beside the caller is:
  ```bash
  test "${HERDR_ENV:-}" = 1 || exit 0          # only act inside a herdr pane
  herdr pane split --current --direction right --cwd "$PWD" --no-focus   # returns .result.pane.pane_id
  herdr pane run <pane_id> "npm run dev"
  herdr pane close <pane_id>
  ```
  The skill says: "An omitted `pane split` target uses the calling pane when `HERDR_PANE_ID` is available". It also says: "Split a wide pane to the right and a narrow or tall pane down. Avoid repeated same-direction splits". Sources: https://raw.githubusercontent.com/herdrdev/herdr/master/skills/herdr/SKILL.md, https://herdr.dev/tui/docs/cli-reference/
- The full split signature is `herdr pane split [<pane_id>|--pane ID|--current] --direction right|down [--ratio FLOAT] [--cwd PATH] [--env KEY=VALUE] ...`. Related commands are `pane layout`, `pane resize --direction … --amount`, `pane swap`, `pane zoom`, `pane rename`, and `pane report-metadata --title`. The raw socket methods are `pane.split`, `layout.set_split_ratio`, and others. Sources: https://herdr.dev/tui/docs/cli-reference/, https://herdr.dev/docs/socket-api/
- herdr injects these variables into each pane process: `HERDR_ENV=1`, `HERDR_SOCKET_PATH`, `HERDR_WORKSPACE_ID`, `HERDR_TAB_ID`, `HERDR_PANE_ID`. Source: https://herdr.dev/docs/socket-api/
- **Not found:** an automatic "equalize/rebalance" layout command. Layout adjusts only through `--ratio`, `pane resize`, and `layout.set_split_ratio`. The skill gives a heuristic (right when wide, down when tall) rather than automatic tiling.

### 1c. Can a Claude Code hook drive herdr? (Inference, with supporting facts)

- `SubagentStart` input has `agent_id` and `agent_type`. `SubagentStop` adds `agent_transcript_path` and `last_assistant_message`. Both match on agent type (`general-purpose`, `Explore`, `Plan`, custom names, `^plugin:name$`). `SubagentStart` cannot block. Source: https://code.claude.com/docs/en/hooks#subagentstart
- Subagent transcripts are stored at `~/.claude/projects/{project}/{sessionId}/subagents/agent-{agentId}.jsonl`. Source: https://code.claude.com/docs/en/sub-agents (resume subagents section)
- Hooks run as child processes of Claude Code, so a Claude session started inside a herdr pane passes `HERDR_ENV` and `HERDR_PANE_ID` on to its hooks. That makes `herdr pane split --current …` from a `SubagentStart` hook feasible. The pane could `tail -f` that subagent's `agent-<id>.jsonl`, through a small formatter, and a `SubagentStop` hook could close it. This is **Inference**: herdr documents env injection, and Claude Code documents hooks as shell commands, but neither documents this pairing.
- A hook has no TTY ("Hooks run without a controlling terminal"). That doesn't matter here, because `herdr` talks to its socket, not to the TTY. Source: https://code.claude.com/docs/en/hooks#emit-terminal-notifications
- Claude itself can also drive herdr through Bash by following the herdr skill: `npx skills add herdrdev/herdr --skill herdr`, or `herdr --skill`. Source: https://herdr.dev/docs/agent-skill/

### 1d. Claude Code agent teams and split panes (Confirmed)

- Agent teams are experimental. Enable them with `{"env": {"CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS": "1"}}`. Source: https://code.claude.com/docs/en/agent-teams
- The `teammateMode` setting (any settings file) takes `"in-process"` (default), `"auto"` (split panes inside tmux, or in iTerm2 with `it2` on PATH or tmux installed), `"tmux"`, or `"iterm2"` (needs the `it2` CLI plus iTerm2 → Settings → General → Magic → Enable Python API). The per-session flag `claude --teammate-mode auto` is experimental and doesn't appear in `--help`. Sources: https://code.claude.com/docs/en/settings-reference#teammatemode, https://code.claude.com/docs/en/agent-teams#choose-a-display-mode
- **Only tmux and iTerm2 are supported** for split panes: "Split panes require tmux or iTerm2". herdr, Ghostty, WezTerm, and Kitty are not listed. With `"tmux"` mode outside tmux, the panes open in a separate tmux server `claude-swarm-<lead-pid>` (session `claude-swarm`), and you can watch it from another terminal. Source: agent-teams page.
- Workaround (Inference): inside herdr, set `teammateMode: "tmux"`, then attach to the `claude-swarm` tmux session in a herdr sibling pane with `tmux -L claude-swarm-<pid> attach -t claude-swarm`.
- With teams enabled, "a subagent that Claude names launches as a teammate". Named Agent-tool calls therefore become teammates and get panes. Unnamed subagents, forks, and calls with `isolation` stay subagents. Teammates also need an interactive session; `-p` never spawns them. Source: https://code.claude.com/docs/en/agent-teams#how-claude-starts-agent-teams
- Plain subagents appear in the **subagent panel below the prompt** (open with arrows + Enter, or `/tasks`). **Not found:** any setting that gives ordinary subagents their own terminal pane. Source: https://code.claude.com/docs/en/sub-agents (finished subagents in the panel)
- A Claude Code **mod** can open its own pane inside Claude's UI with `$.ui.open({id})`. It's "a sidebar beside the transcript in a wide fullscreen terminal". A mod can also hook `agent.spawn`, which fires when a subagent or teammate starts. A custom mod could therefore draw a per-subagent pane inside Claude Code. That is **Inference** about a custom build; nothing built-in does it. Sources: https://code.claude.com/docs/en/plugins/mods/interface#pick-where-to-draw, https://code.claude.com/docs/en/plugins/mods/reference#subagent-starts

**Verdict: partly possible.**
- Teammates get real split panes, but only in tmux or iTerm2 (`CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1` + `teammateMode: "auto"|"tmux"|"iterm2"`).
- Plain subagents can't get a native pane.
- Recommended: an opt-in `SubagentStart`/`SubagentStop` hook pair that runs only when `HERDR_ENV=1`. It would call `herdr pane split --current --direction right|down --no-focus` and tail the subagent transcript, then `herdr pane close` on stop, keeping a map from `agent_id` to pane ID in `.workflow/.panes/`. Use agent teams with tmux only where real interactive panes are needed.

---

## 2. Permission prompts on credential checks

### What triggers it (Confirmed)

- **Auto mode classifier, blocked by default:** "Printing a live credential or token into the transcript or a file". Also secrets leaving the repo in commits, pushes, or PRs, reading host credentials that don't belong to the task, and writing to a secret manager. **Allowed by default:** "Reading `.env` and sending credentials to their matching API". Source: https://code.claude.com/docs/en/permission-modes (what the classifier blocks or allows by default)
- **Decision order in auto mode:**
  1. Allow, ask, and deny rules resolve first, with exceptions.
  2. Read-only actions are auto-approved.
  3. Everything else goes to the classifier.

  Broad allow rules are **dropped** in auto mode: `Bash(*)`, `Bash(python*)`, `Bash(timeout *)`, rules that start with a wildcard, some wildcarded paths, package-manager run commands. "Narrow rules like `Bash(npm test)` stay in effect." Source: same page, "How the classifier evaluates actions".
- **Manual mode:** only built-in read-only commands run without a prompt: `ls`, `cat`, `echo`, `pwd`, `head`, `grep`, `which`, read-only `git`, and so on. `ps` with the `e` option prompts "because that option prints process environment variables". Compound commands need every subcommand allowed (separators `&&`, `||`, `;`, `|`, `&`, newline). An allow rule doesn't match past a leading assignment of a variable that isn't on the known-safe list. Source: https://code.claude.com/docs/en/permissions#read-only-commands, #compound-commands

### Documented ways to avoid the prompt (Confirmed)

1. **Narrow allow rules** in `.claude/settings.json`:
   ```json
   {"permissions": {"allow": [
     "Bash(python3 .workflow/scripts/agent37-run.py --check)",
     "Bash(uv run --with modal .workflow/scripts/modal-run.py --check)",
     "Bash(.workflow/scripts/check-secrets.sh)",
     "Bash(gitleaks git --pre-commit --redact --staged *)"
   ]}}
   ```
   Syntax: a `*` after a space also matches the bare command, and `:*` is equivalent. Put the `*` after the subcommand. Source: https://code.claude.com/docs/en/permissions#wildcard-patterns. These rules stay active in auto mode because they're narrow. Caveat: `uv run` is a package-manager runner, which auto mode may drop when it is wildcarded. An exact string is safest.
2. **PreToolUse hook** returning `{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow","permissionDecisionReason":"…"}}`. It "skips the permission prompt", but deny and ask rules are still evaluated, and it can't approve critical-path `rm`. Source: https://code.claude.com/docs/en/hooks#pretooluse-decision-control, https://code.claude.com/docs/en/permissions#precedence-among-rules-hooks-and-mods
3. **PermissionRequest hook** returning `{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}`. It runs only when a prompt is about to show, and it can also return `updatedPermissions` (`addRules` to `localSettings`, …). Source: https://code.claude.com/docs/en/hooks#permissionrequest
4. **`autoMode` prose rules** (`environment`, `allow`, `soft_deny`, `hard_deny`, each with `"$defaults"`). These are read **only** from `~/.claude/settings.json`, managed settings, or `--settings`. They are **not** read from the project's `.claude/settings.json` or `.claude/settings.local.json`, so the kit can't ship them per project. Inspect with `claude auto-mode defaults|config|critique`. Source: https://code.claude.com/docs/en/auto-mode-config
5. **PostToolUse `classifierContext`**, which annotates a result for the classifier (v2.1.236+). Source: https://code.claude.com/docs/en/permission-modes ("You can annotate a call's result…")

### Recommended safe pattern

- Ship one project script, `.workflow/scripts/check-secrets.sh`. It must never echo values: print only `AGENT37_API_KEY: present|absent`, and test with `[ -n "${VAR:-}" ]` or `test -f ~/.modal.toml`. Allow it with an **exact** rule `Bash(.workflow/scripts/check-secrets.sh)`. Do the same for the existing `--check` entry points in `agent37-run.py` and `modal-run.py`.
- For the leak scan, use `gitleaks git --pre-commit --redact --staged` (`--redact` defaults to 100%), never `git diff | grep KEY`. Source: https://github.com/gitleaks/gitleaks (README flag list, `.pre-commit-hooks.yaml`)
- Tell the stage playbooks never to run `echo $X`, `env`, `printenv`, or `ps e`. The auto-mode classifier blocks printing a live credential, so those forms will keep being refused.
- Don't use a broad `Bash(*)` allow or a blanket PreToolUse "allow" (auto mode drops `Bash(*)` anyway).
- Optional hardening: add an `ask` rule for `Edit(.workflow/scripts/**)`. Otherwise Claude could rewrite an allow-listed script and then run it.

**Verdict: possible.** Recommended approach: wrap every credential check in a script that reports only presence, approve it with an exact-match `permissions.allow` rule, and use `gitleaks --redact` for leak scans. A PreToolUse hook is an alternative but adds more risk than it saves. `autoMode` rules can only be documented as an optional step in the user's `~/.claude/settings.json`.

---

## 3. Notifications and sound

### Built-in (Confirmed)

- `preferredNotifChannel` (any settings file; shown in `/config` as "Local notifications") takes one of:
  - `"auto"`: desktop notification in iTerm2, Ghostty, or Kitty; bell in Terminal.app only when its audible bell is off.
  - `"terminal_bell"`
  - `"iterm2"`
  - `"iterm2_with_bell"`
  - `"kitty"`
  - `"ghostty"`
  - `"notifications_disabled"`

  Source: https://code.claude.com/docs/en/settings-reference#preferrednotifchannel
- Apple Terminal by default plays **no sound**. Set `"terminal_bell"` and turn on Settings → Profiles → Advanced → Audible bell. `/terminal-setup` turns the profile's audible bell **off**. Inside tmux, set `set -g allow-passthrough on` for OSC notifications to reach the outer terminal. Source: https://code.claude.com/docs/en/terminal-config#get-a-terminal-bell-or-notification
- Terminals that implement OSC 7501 show each session's working, waiting, or done state (v2.1.295+). Source: same page, "See session status in your terminal".

### Notification hook (Confirmed)

- Input fields: `message`, optional `title`, `notification_type`, plus the common fields (`session_id`, `transcript_path`, `cwd`, `hook_event_name`).
- Matcher values: `permission_prompt`, `idle_prompt`, `auth_success`, `auth_storage_failure`, `elicitation_dialog`, `elicitation_url_dialog`, `elicitation_complete`, `elicitation_response`, `agent_needs_input`, `agent_completed`, `quota_auto_resume_fired|stale|disabled`, `plugin_notification`.
- Timing: `permission_prompt` fires after about 6 s with no typing. `idle_prompt` fires about 60 s after Claude finishes, only if you haven't typed and no background agent is running. For an **immediate** permission alert, use `PermissionRequest` instead.
- The hook can't block. It can return `{"terminalSequence": "<OSC 9/99/777 or BEL>"}` so Claude Code writes the sequence itself.
- The hook fires even when `preferredNotifChannel` is `notifications_disabled`.

Source: https://code.claude.com/docs/en/hooks#notification, #emit-terminal-notifications, #permissionrequest

The kit's current single unmatched `Notification` entry fires for every type, including `auth_success` and `elicitation_complete`. Split it by matcher: `permission_prompt|elicitation_dialog|agent_needs_input` → loud sound; `idle_prompt` → soft sound.

### macOS sound from a shell (Confirmed from local `afplay -h` and the Claude Code docs)

- `afplay [-v VOLUME] [-t SECONDS] [-r RATE] file`, for example `afplay -v 2 /System/Library/Sounds/Glass.aiff`. Bundled sounds: Basso, Blow, Bottle, Frog, Funk, Glass, Hero, Morse, Ping, Pop, Purr, Sosumi, Submarine, Tink (`ls /System/Library/Sounds`). The `man afplay` page is dated 2007 and lists only `-h`. The full option list comes from `afplay -h` (v2.0). Claude Code's own example is `afplay /System/Library/Sounds/Glass.aiff`. Source: https://code.claude.com/docs/en/terminal-config#play-a-sound-with-a-notification-hook
- AppleScript: `display notification "…" with title "…" subtitle "…" sound name "Frog"`. Source: https://developer.apple.com/library/archive/documentation/LanguagesUtilities/Conceptual/MacAutomationScriptingGuide/DisplayNotifications.html
- `osascript` notifications are attributed to **Script Editor**. If Script Editor lacks notification permission, "the command fails silently, and macOS won't prompt you". Enable it in System Settings → Notifications → Script Editor. Source: https://code.claude.com/docs/en/hooks-guide#get-notified-when-claude-needs-input

### Focus and notification settings

- Per-app settings: "Allow notifications", "Play sound for notification", time-sensitive alerts. Time-sensitive alerts break through Focus only if the app is also allowed in that Focus. Source: https://support.apple.com/guide/mac-help/notifications-settings-on-mac-mh40583/mac
- "The alert volume is relative to the output volume of your Mac." Source: https://support.apple.com/guide/mac-help/mchl9777ee30/mac
- **Inference (not stated by Apple):** Focus silences notification banners and their sounds, which covers `display notification … sound name` and the terminal app's notifications. A plain `afplay` or `say` process is ordinary audio output, not a notification, so Focus shouldn't gate it, but mute and output volume still apply. A terminal BEL is played by the terminal app at **alert** volume. Forum reports are inconsistent, so test on the target macOS version.

**Verdict: possible.** Recommended approach:
- Use `afplay -v 2 /System/Library/Sounds/Glass.aiff &` (or Hero or Sosumi) as the primary signal, because it doesn't depend on notification permission or Focus.
- Add `osascript display notification` as the visual signal, with a one-time check that Script Editor has notification permission.
- Split the matchers as above, and add a `PermissionRequest` hook for immediate alerts.
- Optionally set `"preferredNotifChannel": "terminal_bell"` (or `"iterm2_with_bell"`).

---

## 4. Linear: assignee vs agent (delegate)

- **Confirmed:** "Assigning an issue to your app now sets it as the `delegate`, not the `assignee`". The human remains the assignee. Agents act like workspace users that can be @mentioned and delegated issues, they aren't billable users, and they can't be project members or leads. Source: https://linear.app/developers/agents
- **Confirmed:** "Delegate an issue to an agent while keeping a human teammate as the assignee… The assignee remains responsible for the work". Delegated issues still appear in the assignee's My Issues, and views and search can filter by Agent. The agent must have access to the issue's team. Source: https://linear.app/docs/assigning-issues.md
- **Agent identity requirements (Confirmed):**
  - An OAuth2 app installed with `actor=app` in the authorize URL; this needs a workspace admin, and `actor=app` can't also request `admin`.
  - Scopes `app:assignable` (can be delegated) and `app:mentionable`.
  - Webhooks with "Agent session events" turned on. A delegation or mention creates an `AgentSessionEvent` (`created`), and the agent should emit a `thought` activity within 10 s.

  Source: https://linear.app/developers/agents
- **Official Linear MCP server (Confirmed from the live tool schema):**
  - `save_issue` has `assignee` ("User ID, name, email, or \"me\"") **and** `delegate` ("Agent name or ID…").
  - `list_issues` filters by `assignee: "me"` and by `delegate`, and can return `delegate`/`delegateId`.
  - Setup: `claude mcp add --transport http linear-server https://mcp.linear.app/mcp`, then `/mcp` for OAuth 2.1.
  - Through OAuth, the MCP acts as the signed-in **user**; with a bearer token it can act "as an `app` user".

  Sources: tool schema of `mcp__linear-server__save_issue` / `list_issues` (mcp.linear.app), https://linear.app/docs/mcp.md
- So `assignee: "me"` works. `delegate` accepts only an **installed agent (app user)**. Claude Code via MCP is not an agent identity, so it can't name itself as delegate. **Inference** from the schema description and the agent docs.
- **Claude/Claude Code Linear agent:** Linear's agent directory lists 42 agents and **none is a first-party Anthropic/Claude entry**. Third-party agents that run Claude Code include Cyrus ("Your Claude Code powered Linear agent"), Merlin, Kadmo, Boxes.dev, ThriveOnDev, and Comma. Linear's own "Linear Agent" coding sessions are reported to use Claude Code and Codex. Source: https://linear.app/integrations/agents. The `/docs/coding-sessions` page returned 404, so that last point is unverified beyond search snippets.

**Verdict: partly possible.**
- The kit can reliably set `assignee: "me"` through the official MCP.
- An agent shows as "responsible" only via `delegate`, which needs an installed agent app. Options: build your own OAuth `actor=app` app with `app:assignable`, or install a third-party one such as Cyrus.
- Recommended: assign issues to "me", add a label such as `agent:claude-code` (or a comment) to show Claude is doing the work, and set `delegate` only if the workspace has an installed agent the user chooses.

---

## 5. Status line and usage

### Setting (Confirmed)

```json
{"statusLine": {"type": "command", "command": ".claude/statusline.sh", "padding": 0, "refreshInterval": 5, "hideVimModeIndicator": false}}
```

- `refreshInterval` has a minimum of 1 s and re-runs the command on a timer as well as on events.
- Events that trigger an update: a new assistant message, `/compact`, a permission-mode change, a vim toggle, a command change, a rate-limit reset, or prompt cache expiry. Updates are debounced by 300 ms.
- Output can be multi-line, with ANSI colors and OSC 8 links. `COLUMNS` and `LINES` are provided.
- The status line hides during permission prompts.

Source: https://code.claude.com/docs/en/statusline

### stdin JSON fields (Confirmed)

| Group | Fields |
| - | - |
| Model and session | `model.id`, `model.display_name`, `session_id`, `session_name`, `prompt_id`, `transcript_path`, `version`, `output_style.name`, `agent.name`, `vim.mode` |
| Workspace | `cwd`, `workspace.current_dir`, `workspace.project_dir`, `workspace.added_dirs`, `workspace.git_worktree`, `workspace.repo.{host,owner,name}` |
| Cost | `cost.total_cost_usd`, `cost.total_duration_ms`, `cost.total_api_duration_ms`, `cost.total_lines_added`, `cost.total_lines_removed` |
| Context window | `context_window.{total_input_tokens,total_output_tokens,context_window_size,used_percentage,remaining_percentage,current_usage}`, `exceeds_200k_tokens` |
| Rate limits | `rate_limits.five_hour.{used_percentage,resets_at}`, `rate_limits.seven_day.{…}` (Pro/Max/Ultra only, after the first response); `rate_limits.spend_limit.*` (gateway) |
| Other | `prompt_cache`, `fast_mode`, `effort.level`, `thinking.enabled`, `pr.{number,url,review_state,kind}`, `worktree.{name,path,branch,original_cwd,original_branch}` |

Note: `used_percentage` is measured against the auto-compact window (since v2.1.336).

### Custom values (Confirmed)

The script "displays whatever your script prints", so it can `cat .workflow/dev-server.url` and print it as an OSC 8 link. Use `refreshInterval` when the value changes outside Claude's events. Source: statusline page.

### Built-in commands (Confirmed)

- `/usage` shows session cost, plan usage limits, and stats. `/cost` and `/stats` are aliases.
- `/context` shows a context-usage grid.
- `/status` shows version, model, and account.

Source: https://code.claude.com/docs/en/commands. **Not found:** a setting that pins usage on screen without a statusLine. The statusLine (or a mod's band or pane) is the persistent mechanism.

**Verdict: possible.** Recommended approach: ship `.claude/statusline.sh` (Python, so there's no jq dependency) showing `stage | model | ctx % | 5h % (reset hh:mm) | 7d % | $cost | preview URL`. Set `refreshInterval: 5` and register it in the installed `settings.json`. Project settings take precedence over user settings (https://code.claude.com/docs/en/settings#settings-precedence), so a project `statusLine` replaces the user's own. Make it opt-in, or put it in `.claude/settings.local.json`.

---

## 6. Keeping a localhost preview always visible

- **statusLine** (Section 5): print the URL from `.workflow/dev-server.url` as an OSC 8 clickable link. Confirmed works in iTerm2, Kitty, and WezTerm. Source: https://code.claude.com/docs/en/statusline
- **Mods (Confirmed, built-in capability):** a mod can open a pane ("a sidebar beside the transcript in a wide fullscreen terminal, or a framed region above the prompt otherwise") or a band above the prompt. It can redraw on a timer with `$.clock.every(…)` + `$.ui.invalidate('ui.render')` and render a `Link` element. Mods work in the CLI, Desktop, and VS Code, but not in `claude -p`. They install as plugins (`claude plugin install <name>@<marketplace>`). In Desktop and VS Code a `Link` must be `https:` or `http://localhost…`. Sources: https://code.claude.com/docs/en/plugins/mods/overview, https://code.claude.com/docs/en/plugins/mods/interface
- **Terminal title (Confirmed):** a hook can return `{"terminalSequence": "\u001b]2;my-app · http://localhost:3000\u0007"}`. OSC 0/1/2 are allowlisted. Source: https://code.claude.com/docs/en/hooks#emit-terminal-notifications
- **herdr pane:** `herdr pane split --current --direction down --ratio 0.25 --no-focus` + `herdr pane run <id> "npm run dev"`. The dev server log and URL stay visible beside Claude. Source: Section 1b.
- **Built-in browser preview: Desktop app only (Confirmed).** Claude can start a dev server and open it in the Desktop **Browser pane**, and auto-verify with screenshots. Configuration lives in `.claude/launch.json` (`version`, `configurations[{name, runtimeExecutable, runtimeArgs, port, cwd, env, autoPort, url}]`, `autoVerify`). It isn't available in Desktop SSH sessions. **Not found:** an equivalent browser pane in the terminal CLI. Source: https://code.claude.com/docs/en/desktop#preview-your-app, #configure-preview-servers

**Verdict: possible.** Recommended approach:
- Write the URL to `.workflow/dev-server.url` when the dev server starts.
- Show it in the statusLine with an OSC 8 link (zero dependencies).
- Optionally run the server in a herdr side pane.
- Ship a `.claude/launch.json` for Desktop users.
- A mod pane is the richest option, but it requires the plugin route (Section 7).

---

## 7. Distributing updates: copy-based install.sh vs a plugin marketplace

### Plugin facts (Confirmed)

- **Layout:** `.claude-plugin/plugin.json` (`name`, `description`, `version`), with `commands/`, `skills/<name>/SKILL.md`, `agents/`, `hooks/hooks.json` (same shape as settings `hooks`), `.mcp.json`, `monitors/`, `output-styles/`, `themes/`, `bin/` (added to the Bash PATH), and `scripts/` at the plugin root. Hooks reference `"${CLAUDE_PLUGIN_ROOT}"/scripts/x.sh`. Persistent plugin data goes in `${CLAUDE_PLUGIN_DATA}` (`~/.claude/plugins/data/<id>/`). A `CLAUDE.md` at the plugin root **is not loaded**. Sources: https://code.claude.com/docs/en/plugins/manifest-reference (standard layout, environment variables), https://code.claude.com/docs/en/plugins/create
- **Names are namespaced:** plugin commands become `/<plugin>:next` rather than `/next`. Source: plugins/create.
- **Marketplace:** a repo with `.claude-plugin/marketplace.json`:
  ```json
  {"name":"agentic-workflow","owner":{"name":"…"},"plugins":[{"name":"workflow","source":"./plugins/workflow"}]}
  ```
  Source: https://code.claude.com/docs/en/plugins/create-marketplace
- **Project enablement**, in `.claude/settings.json`:
  ```json
  {"extraKnownMarketplaces":{"agentic-workflow":{"source":{"source":"github","repo":"<owner>/agentic-workflow"},"autoUpdate":true}},
   "enabledPlugins":{"workflow@agentic-workflow":true}}
  ```
  `extraKnownMarketplaces` from a repo is honored only after workspace trust. `enabledPlugins` in project settings "doesn't install them, so each user installs them": `claude plugin install workflow@agentic-workflow --scope project`. Sources: https://code.claude.com/docs/en/settings-reference#enabledplugins, #extraknownmarketplaces, https://code.claude.com/docs/en/plugins/loading (enabled in project settings but not installed)
- **Updates:**
  - Auto-update is **off by default** for third-party marketplaces. Turn it on through `/plugin` → Marketplaces, or with `"autoUpdate": true` on the `extraKnownMarketplaces` entry.
  - Manual updates: `claude plugin update <plugin>@<marketplace>` or `/plugin marketplace update <name>`, then `/reload-plugins`.
  - Either bump `version` on every release or omit it, so the commit SHA is used. A fixed `version` with new commits means users keep the old copy.

  Sources: https://code.claude.com/docs/en/plugins/install#keep-plugins-updated, https://code.claude.com/docs/en/plugins/host-marketplace#turn-on-auto-update, #release-a-new-version
- **Limits:** a plugin ships no per-project files. `.workflow/state.json`, stage playbooks the user edits, `CLAUDE.md`, `permissions`, `statusLine`, and `env` aren't plugin components (the standard layout table has no settings entry). `${CLAUDE_PLUGIN_ROOT}` changes on update, so "don't write state there". Sources: plugins/manifest-reference (standard layout, `CLAUDE_PLUGIN_ROOT` note). **Inference:** project state must still be created by a bootstrap command, such as a plugin `/workflow:init` that writes `.workflow/`.

### Comparison

| | (a) install.sh copy + upgrade | (b) Plugin marketplace |
| - | - | - |
| Update path | Re-run installer per project | `claude plugin update` or auto-update once |
| Per-project state, settings, CLAUDE.md | Yes | No (needs a bootstrap command) |
| Command names | `/next` | `/workflow:next` |
| Hooks and permissions in project settings | Merged by script | Hooks yes (`hooks.json`); permissions/statusLine no |
| Mods (panes) | No | Yes |
| Offline, no Claude CLI dependency | Yes | Needs marketplace access |

**Verdict: possible (hybrid recommended).**
- Move the stateless parts into a plugin, published from this repo's `.claude-plugin/marketplace.json`: commands→skills, hooks, the agent37/modal scripts in `bin/`, and an optional mod for a preview pane. Users then get them through plugin update or auto-update.
- Keep a slim `install.sh` (or a `/workflow:init` skill) for per-project files: `.workflow/state.json`, stages, `CLAUDE.md` block, `permissions.allow`, `statusLine`, and `enabledPlugins` + `extraKnownMarketplaces`.
- Make the installer idempotent:
  - Write `.workflow/.kit-version`.
  - Merge JSON by key, not overwrite.
  - Never touch `state.json`.
  - Back up any file a user modified, detected by checksum against the manifest of the last installed version.

---

## 8. Parallel or separate sessions (Confirmed; source https://code.claude.com/docs/en/cli-reference unless noted)

- `claude --worktree <name>` / `-w <name>` starts in `<repo>/.claude/worktrees/<name>`. Add `--tmux` (or `--tmux=classic`) to open it in a tmux or iTerm2 pane. `.worktreeinclude` copies gitignored files such as `.env`. Resume with `claude --worktree <name> --resume <session-id>`. Subagents can use `isolation: worktree` in frontmatter. Source: https://code.claude.com/docs/en/worktrees
- **Background agents and agent view (research preview):**
  - `claude --bg "task"` / `--background` starts a background session and prints its ID.
  - `claude agents` opens agent view (`--json` for scripts).
  - `claude attach <id>`, `claude stop <id>`, `claude respawn <id>`.
  - In-session: `/background [prompt]` detaches, and `/fork [prompt]` copies the conversation into a new background session while you keep working.

  Background sessions move into a worktree before editing. Sources: https://code.claude.com/docs/en/agent-view, https://code.claude.com/docs/en/commands
- `/branch [name]` branches the conversation and switches into the branch. `claude --resume <id> --fork-session` resumes under a new session ID.
- Headless: `claude -p "…"` (`--output-format`, `--bare` skips project hooks and skills). Source: https://code.claude.com/docs/en/headless
- Cloud: `claude --cloud "task"` (`--remote` is a deprecated alias), and `claude --teleport` pulls a cloud session into the local terminal. Source: https://code.claude.com/docs/en/claude-code-on-the-web
- Cross-session messaging lets sessions pass findings to each other. Source: https://code.claude.com/docs/en/cross-session-messaging
- In-session: background subagents, managed with `/tasks`. Overview: https://code.claude.com/docs/en/agents

**Verdict: possible.** Recommended approach:
- Research stages: `/fork "research X, write docs/research/…"`, or `claude --bg` from the shell, monitored with `claude agents`.
- Parallel implementation: `claude -w <story-id> --tmux` (or a herdr sibling pane running `claude -w <id>`).
- Avoid `-p` for anything that needs approvals.

---

## 9. Per-stage screenshots

- **Chrome DevTools MCP** `take_screenshot` takes `pageId` (required), `filePath`, `format` (png|jpeg|webp), `fullPage`, `quality`, `uid` (element), and `omitBackground`. Install for Claude Code: `/plugin marketplace add ChromeDevTools/chrome-devtools-mcp` then `/plugin install chrome-devtools-mcp@chrome-devtools-plugins`. Sources: live tool schema of `mcp__chrome-devtools__take_screenshot`, https://github.com/ChromeDevTools/chrome-devtools-mcp
- **Playwright MCP** `browser_take_screenshot` takes `filename` (relative to the workspace root), `fullPage`, `type`, `element`, and `target`. The server option `--output-dir` sets where automatically named files go. Install: `claude mcp add playwright npx @playwright/mcp@latest`. Source: https://github.com/microsoft/playwright-mcp
- **Playwright CLI (no MCP; agent-friendly):** `playwright-cli screenshot [ref] --filename=f --type=png|jpeg|webp --full-page --hires`. Source: https://github.com/microsoft/playwright-cli (README, via Context7 `/microsoft/playwright-cli`), https://playwright.dev/docs/getting-started-cli
- Desktop-app users get auto-verify screenshots from the Browser pane (Section 6).
- **Storage:** no source defines a convention, so this is a recommendation.
  - Save to `docs/screenshots/<stage-id>/<YYYYMMDD-HHMM>-<viewport>-<slug>.png` (for example `08-verify-and-browser/…-desktop-home.png`), with an `INDEX.md` per stage.
  - Commit only curated shots, or use Git LFS. Claude Code doesn't fetch LFS content for marketplaces, but that limit doesn't apply to app repos.
  - Gitignore the bulk raw captures under `.workflow/artifacts/`.

**Verdict: possible.** Recommended approach: use Playwright CLI as the default (scriptable, no MCP token overhead, `--filename` + `--full-page`), with Chrome DevTools MCP `take_screenshot` (`filePath`, `fullPage`) when the agent is already driving Chrome. Make "capture desktop and mobile screenshots into `docs/screenshots/<stage>/`" an exit criterion in stage 08.

---

## 10. GitHub CLI: create a private repo from a local directory (Confirmed)

- From `gh repo create --help` (local) and https://cli.github.com/manual/gh_repo_create:
  - `-s, --source string`: "Specify path to local repository to use as source"
  - `-r, --remote string`: "Specify remote name for the new repository"
  - `--push`: "Push local commits to the new repository"
  - `--private` / `--public` / `--internal`
  - "To create a remote repository non-interactively, supply the repository name and one of `--public`, `--private`, or `--internal`."
- Command:
  ```bash
  gh repo create <name> --private --source=. --remote=origin --push [--description "…"]
  ```
  The directory must already be a git repo with at least one commit for `--push` to push anything. The documented example (`gh repo create my-project --private --source=. --remote=upstream`) omits `--push`, and adding it follows from the flag help.

**Verdict: possible.** Recommended approach: in stage 00/06, run `git init && git add -A && git commit -m "chore: initial commit"` (after a `gitleaks --redact` scan), then `gh repo create "$NAME" --private --source=. --remote=origin --push`.

---

## Summary of verdicts

| # | Topic | Verdict |
| - | - | - |
| 1 | herdr / panes for agents | Partly: teams get panes in tmux and iTerm2 only; subagent panes via a herdr hook pair (inference) or a custom mod |
| 2 | Credential-check prompts | Possible: presence-only script + exact `permissions.allow`; `gitleaks --redact` |
| 3 | Loud notifications | Possible: `afplay -v` + split Notification matchers + `PermissionRequest` hook |
| 4 | Linear agent as responsible | Partly: `assignee:"me"` yes; `delegate` needs an installed `actor=app` agent; no first-party Claude agent |
| 5 | Status line / usage | Possible: rich stdin JSON incl. `rate_limits`; custom URL via file + `refreshInterval` |
| 6 | Persistent preview | Possible: statusLine OSC 8 link, herdr pane, mod pane; browser pane in Desktop only |
| 7 | Distributing updates | Possible: hybrid plugin (stateless) + idempotent installer (per-project state) |
| 8 | Parallel sessions | Possible: `-w/--worktree`, `--tmux`, `--bg`, `claude agents`, `/fork`, `--fork-session`, `--cloud` |
| 9 | Screenshots | Possible: Playwright CLI / DevTools MCP to `docs/screenshots/<stage>/` |
| 10 | `gh repo create` | Possible: `--private --source=. --remote=origin --push` |
