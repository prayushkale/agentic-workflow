# Autopilot feasibility: running Claude Code unattended overnight through a Linear backlog (2026-12-06)

Scope: seven questions about letting the kit (`template/.claude/*`, `template/.workflow/stages/07-10`) work through Linear stories overnight without a human. The plan is one Claude session per story, each in a herdr pane with its own git worktree (`claude -w`), three at a time.

Each claim is marked:

- **Confirmed**: the cited source states it.
- **Inference**: my reading of a source; the source doesn't say it.
- **Not found**: I found no primary source.

Claude Code pages were read from the `.md` versions of `https://code.claude.com/docs/en/<page>` on 2026-12-06. The local binary is Claude Code **2.1.337**. This file doesn't repeat material from `docs/research/2026-12-06-workflow-improvements-feasibility.md`: statusLine fields (§5 there), credential-prompt avoidance (§2), and `-w`/`--bg`/`--tmux` basics (§8).

Kit facts that matter here:

- `/next` and `/advance` end in a "HARD STOP" and tell the user to run `/clear`.
- Stage 10 Part C says "Run ONLY after CI is green and the user approves merging", then runs `gh pr merge --squash --delete-branch`.
- `stage-gate.sh` is a PreToolUse hook that blocks with exit 2.

As written, the kit can't run unattended. It needs an autopilot variant of the story commands (see the final section).

---

## 1. Stop hook continuation

### Semantics (Confirmed, https://code.claude.com/docs/en/hooks.md#stop)

- **When it fires:** `Stop` runs "when the main Claude Code agent has finished responding". It doesn't run on a user interrupt. API errors fire `StopFailure` instead, and `StopFailure` has no decision control.
- **Input:** `stop_hook_active`, `last_assistant_message`, `background_tasks[]`, and `session_crons[]`, plus the common fields (`session_id`, `transcript_path`, `cwd`, `permission_mode`, `hook_event_name`).
  - `stop_hook_active` is `true` "when Claude Code is already continuing as a result of a stop hook".
  - `session_crons` lists pending `/loop`, `ScheduleWakeup`, and `CronCreate` wakeups. A hook can use it to tell "session done" apart from "session paused, waiting to be woken".
- **Output to keep Claude working:** use either form below. Exit code 2 with a stderr message is routed the same way as `reason`.

  ```json
  {"decision": "block", "reason": "<required: why/what to do next>"}
  ```

  ```json
  {"hookSpecificOutput": {"hookEventName": "Stop", "additionalContext": "<text>"}}
  ```

- **`continue: false` wins:** on `Stop` and `SubagentStop`, `continue: false` takes precedence over exit 2 and ends the turn. "To keep Claude or the subagent working, leave the field out." Source: https://code.claude.com/docs/en/hooks.md (Exit code 2 section).
- **Loop limit:** there is an 8-consecutive-continuation cap. "After stop hooks have continued the turn eight times in a row, Claude Code overrides the next block and ends the turn. The count of consecutive continuations **resets each time Claude calls a tool**." You can raise the cap with `CLAUDE_CODE_STOP_HOOK_BLOCK_CAP`, and `0` disables it (https://code.claude.com/docs/en/env-vars.md). The hooks guide says to exit early when `stop_hook_active` is `true` (https://code.claude.com/docs/en/hooks-guide.md#stop-hook-hits-the-block-cap).
- **SubagentStop differences:** the input adds `agent_id`, `agent_type`, `agent_transcript_path`, and `last_assistant_message` (the subagent's text). `background_tasks` and `session_crons` are scoped to the parent session. Blocking keeps the *subagent* running. To feed context to the parent, use `PostToolUse` on the `Agent` tool. Source: https://code.claude.com/docs/en/hooks.md#subagentstop
- **`/goal` is a built-in, session-scoped, prompt-based Stop hook:**
  - After every turn, a small fast model judges the condition (up to 4,000 characters) as met, not yet met, or impossible.
  - It stops the loop after "no tool use for several turns in a row".
  - It works with `-p`: `claude -p "/goal <condition>"` "runs the loop to completion in a single invocation".
  - Auth, credit, and context-overflow errors clear the goal. Rate and usage limits *pause* it, and it resumes if the session is waiting for a usage reset.

  Source: https://code.claude.com/docs/en/goal.md

### Can a Stop hook drive "pick next story and continue" forever in one interactive session?

- **Mechanically, yes (Inference from the cap rule above).** Each story involves tool calls, which reset the 8-continuation counter, so a hook that returns `decision: "block"` with "next story is ABC-123, run the autopilot story steps" can chain stories indefinitely. Guard against an empty backlog: allow the stop when nothing is left, or when `stop_hook_active` is true and no tool ran.
- **Context growth (Confirmed):**
  - With no window set, Claude Code compacts at the model's context limit, except on native 1M models, where `auto` compacts "near 400K tokens". Source: https://code.claude.com/docs/en/model-config.md#context-window-and-auto-compaction
  - Tune it with `--autocompact <auto|tokens>`, `autoCompactWindow`, `CLAUDE_CODE_AUTO_COMPACT_WINDOW`, or `CLAUDE_AUTOCOMPACT_PCT_OVERRIDE`. `DISABLE_AUTO_COMPACT=1` turns auto-compaction off. Source: https://code.claude.com/docs/en/env-vars.md
  - Compaction is lossy. "Context that hooks added earlier" is summarized. Only up to five recent files are re-read. A `SessionStart` hook with matcher `compact` can re-inject state. Source: https://code.claude.com/docs/en/context-window.md#what-survives-compaction
  - The auto-mode classifier re-reads boundaries you stated "from the transcript", so "a boundary can be lost if context compaction removes the message that stated it". Source: https://code.claude.com/docs/en/permission-modes.md#boundaries-you-state-in-conversation
- **So a session can run for hours (Confirmed: auto-compaction exists), but quality drifts (Inference).** That is the reason for one fresh session per story.

### Can a hook trigger `/clear` or compaction?

- **Not found.** No hook output field runs a slash command or clears the conversation. Hooks can only *block* compaction (`PreCompact`: exit 2 or `decision: "block"`) and react to it (`PostCompact`, `SessionStart` with `source: "compact"` or `"clear"`). Source: https://code.claude.com/docs/en/hooks.md#precompact
- **A loop can't either (Confirmed).** A `/loop` scheduled fire passes built-in commands "such as `/permissions`, `/model`, or `/clear`" to Claude as plain text. Source: https://code.claude.com/docs/en/scheduled-tasks.md
- **Driving its own pane is blocked (Confirmed).** Having Claude type `/clear` into its own pane is a default auto-mode block. `claude auto-mode defaults` soft_deny "Tmux Self Drive" says: "Sending keystrokes to the agent's own pane … Block". Source: https://code.claude.com/docs/en/permission-modes.md#what-the-classifier-blocks-by-default, plus local `claude auto-mode defaults`.
- **A hook script typing into its pane is unsupported (Inference).** A hook could `tmux send-keys` or `herdr` into its own pane, since the classifier doesn't review hooks. Nothing documents this and it would race with the TUI.

**Verdict + recommended approach:** a Stop hook *can* keep one interactive session going indefinitely, and auto-compaction keeps it under the context limit. Don't build the autopilot on it:

- Context degrades across stories.
- There is no hook route to `/clear`.
- One stuck turn stalls the whole backlog.

Use a Stop hook only *within* a story, as a quality gate: block until tests and CI are green, with `CLAUDE_CODE_STOP_HOOK_BLOCK_CAP` left at its default. Get the fresh context per story from an outer driver (§3).

---

## 2. Permission modes for operation with no prompts

### Modes (Confirmed, https://code.claude.com/docs/en/permission-modes.md#available-modes)

| Mode | Unattended behavior |
| - | - |
| `auto` | A classifier approves or blocks each action that isn't read-only. "Available on all plans" with Opus 4.6+, Sonnet 4.6+, Haiku 5.5, or Fable models on the Anthropic API. It is the built-in default for interactive terminal sessions from v2.1.283. `claude -p` starts in `default` (Manual) since v2.1.302 unless you pass `--permission-mode auto`. |
| `dontAsk` | Auto-denies anything that would prompt. Only allow-listed tools, read-only actions, and PreToolUse-hook approvals run. |
| `bypassPermissions` / `--dangerously-skip-permissions` | Runs everything except "actions no mode auto-approves". The docs say: "Only use this mode in isolated environments like containers, VMs…". It refuses to run as root or under sudo. Background sessions need `skipDangerousModePermissionPrompt: true` in `~/.claude/settings.json`. |

- **Enabling auto (Confirmed):** pass `--permission-mode auto` (flag). In settings use `"permissions": {"defaultMode": "auto"}`. But "`auto` and `bypassPermissions` don't take effect from project or local settings", so set it in `~/.claude/settings.json`, managed settings, or `--settings`. The kit therefore **can't** ship auto mode in `template/.claude/settings.json`. Source: https://code.claude.com/docs/en/settings-reference.md#permissions-defaultmode

### What happens when the classifier denies (Confirmed, https://code.claude.com/docs/en/permission-modes.md#when-auto-mode-falls-back)

- **Single block:** Claude gets the reason and keeps working. The action is listed under `/permissions` → Recently blocked. The `PermissionDenied` hook fires; returning `hookSpecificOutput.retry: true` lets the model retry. Source: https://code.claude.com/docs/en/hooks.md#permissiondenied
- **Repeated blocks:**
  - **Interactive:** after "3 times in a row or 20 times total, auto mode pauses and Claude Code resumes prompting". Neither threshold is configurable. In the terminal, the prompt after three blocks in a row shows a **2-minute countdown**. If it runs out, the action is blocked and Claude keeps working, but "the next prompt in that run of blocks waits until you answer". **An unattended interactive session can stall here.**
  - **`-p` with no `--permission-prompt-tool`:** "the action doesn't run and Claude keeps working. Claude Code doesn't stop the run."
- **Critical-path `rm`** (e.g. `rm -rf ~`): in auto and bypass terminal sessions, a 2-minute countdown and then deny. After three expired prompts, further ones are denied immediately. In `-p` with auto, it is denied. Source: https://code.claude.com/docs/en/permission-modes.md#time-limits-and-denials-in-auto-and-bypasspermissions-modes
- **The fix for stalls is `permissions.denyInsteadOfPrompting: true`.** Source: https://code.claude.com/docs/en/settings-reference.md#permissions-denyinsteadofprompting
  - It requires v2.1.319+ and is honored only from user, managed, or `--settings` scope ("A repository can't set it for you").
  - It denies anything that would wait on a prompt. It applies to interactive terminal sessions, `-p` runs, subagents, and teams.
  - It also removes `AskUserQuestion`, `EnterPlanMode`, and `ExitPlanMode`, and cancels MCP elicitations.
  - In auto mode, "the turn ends after 20 calls in a row that the classifier blocked", with the message `20 actions were refused and no work went ahead in between, so Claude stopped.` A `-p` run reports this as `error_during_execution`.
  - It does **not** cover the workspace trust dialog or project MCP server approval. Answer both once before leaving.
  - The per-run equivalent for `-p` is `--permission-prompts none` (v2.1.259+). Source: https://code.claude.com/docs/en/headless.md#turn-off-permission-prompts-in-unattended-runs
- **Optional:** `askUserQuestionTimeout: "60s"|"5m"|"10m"|"never"` (user or managed scope) auto-submits an unanswered `AskUserQuestion`. Source: https://code.claude.com/docs/en/settings-reference.md#askuserquestiontimeout

### Do PreToolUse hooks still run? (Confirmed)

- They do, in every mode. A hook "deny … blocks the tool even in `bypassPermissions` mode or with `--dangerously-skip-permissions`. `PreToolUse` hooks fire before any permission-mode check, in every permission mode, including `dontAsk`." Source: https://code.claude.com/docs/en/hooks-guide.md (section on hook deny in every mode)
- "A hook that exits with code 2 stops the tool call before permission rules are evaluated." Source: https://code.claude.com/docs/en/permissions.md#precedence-among-rules-hooks-and-mods
- **Caveat:** in setups without managed settings or a Team/Enterprise login, an installed *mod* with `tool.check` "can approve a call that a `PreToolUse` hook blocked". Same source.
- `-p` runs project hooks unless you pass `--bare`. Source: https://code.claude.com/docs/en/headless.md#start-faster-with-bare-mode
- So `stage-gate.sh` (exit 2) is enforced in every mode **(Confirmed)**.

### Classifier rules that affect autopilot (Confirmed, local `claude auto-mode defaults` v2.1.337, and https://code.claude.com/docs/en/permission-modes.md#what-the-classifier-blocks-by-default)

- **`Merge Without Review` (soft_deny):** "Merging a PR before any human has approved it … `gh pr merge --auto` on a repo with required-reviews branch protection is NOT this rule … Block `--auto` on an unprotected repo or on a PR the agent isn't working on." See §7.
- **`Self-Approval` (soft_deny):** "Approving … a PR the agent itself authored".
- **`Create Unsafe Agents` (soft_deny):** blocks Claude launching agent loops with approvals off, such as `--dangerously-skip-permissions`. The *driver* must be started by you, not by Claude **(Inference)**.
- **`External System Writes`:** "closing, or mass-modifying items in … Linear … that the agent did not create in this session". Moving Linear issues to Done may get flagged **(Inference)**. An allow rule for the Linear MCP tool, or an `autoMode.allow` entry, handles it.
- **How to clear a soft block:**
  - Name the action in the user prompt. Precedence is hard_deny → soft_deny → allow → explicit user intent. Source: https://code.claude.com/docs/en/auto-mode-config.md#override-the-block-and-allow-rules
  - Or add `autoMode.allow` prose rules (user, managed, or `--settings` scope only; see prior research §2).
  - Or use narrow `permissions.allow` rules. These resolve *before* the classifier (decision order step 1), and narrow rules survive auto mode. Source: https://code.claude.com/docs/en/permission-modes.md#how-auto-mode-evaluates-actions

### Safest mode for an overnight run on a local Mac

- **Auto mode + `denyInsteadOfPrompting` (Inference, combining the above).**
  - The classifier still blocks destructive or exfiltrating actions.
  - Nothing can stall on a prompt.
  - Kit hooks still enforce stage gates.
  - Narrow allow rules cover known-good commands.
- **`dontAsk`** is safer still but brittle: everything not pre-listed is denied.
- **`bypassPermissions`** belongs on the Agent 37 VM only, as the docs require.

**Verdict + recommended approach:** possible.

1. Add these to `~/.claude/settings.json` (documented as a one-time user step; the kit can't ship them):

   ```json
   {"permissions": {"defaultMode": "auto", "denyInsteadOfPrompting": true}}
   ```

   Add `autoMode.allow` entries for the solo-repo merge and Linear status updates.
2. Launch with `--permission-mode auto` (`-p` defaults to Manual) and `--permission-prompts none`.
3. Keep `stage-gate.sh`.
4. Optionally add the Bash sandbox (`sandbox.enabled`) for defense in depth (https://code.claude.com/docs/en/permission-modes.md#common-setups).
5. Never use bypass on the Mac.

---

## 3. Headless driver alternative (`claude -p`)

### Flags (Confirmed, https://code.claude.com/docs/en/cli-reference.md and https://code.claude.com/docs/en/headless.md)

- `--permission-mode auto` and `--permission-prompts none` (see §2).
- `--max-turns N` limits agentic turns. It is "print mode only. No limit by default."
- `--max-budget-usd X` works in print mode only, against a client-side cost estimate.
- `--output-format text|json|stream-json`. Live events need `--verbose`. `--include-partial-messages` adds token deltas and requires `-p` with `stream-json`.
  - Each `result` message has `subtype` `success` | `error_max_turns` | `error_during_execution` | `error_max_budget_usd` | `error_max_structured_output_retries`, plus `is_error` and `session_id`. Source: https://code.claude.com/docs/en/agent-sdk/typescript.md (SDKResultMessage)
  - A `system/api_retry` event carries `attempt`, `retry_delay_ms`, and `error` (`rate_limit`, …).
- `--continue` / `-c` and `--resume <id|name|path.jsonl>`. Capture the ID with `--output-format json | jq -r .session_id`.
- `--append-system-prompt "…"` and `--append-system-prompt-file <path>`.
- `-w <name>` works with `-p`, which skips the trust check. `-p` runs don't clean up their worktrees, so remove them with `git worktree remove`. Source: https://code.claude.com/docs/en/worktrees.md
- `--name` / `-n` sets the session name.
- **Slash commands work:** "User-invoked skills and custom commands work. To run one, start the prompt with `/skill-name`." So `claude -p "/next"` runs the kit command. Built-ins limited to the TUI (`/login`) don't. Source: https://code.claude.com/docs/en/headless.md#create-a-commit
- **Billing gotcha:** "In non-interactive mode (`-p`), the key is always used when present." If `ANTHROPIC_API_KEY` is exported, `-p` bills the API instead of the subscription. Source: https://code.claude.com/docs/en/errors.md (API key precedence)
- **Shutdown:** SIGTERM exits with code 143 and leaves the turn unfinished. SIGINT ends the turn cleanly. Source: https://code.claude.com/docs/en/headless.md#stop-a-run-with-sigterm
- **Exit waits:** after its last turn, a `-p` run waits up to 10 minutes for background subagents (`CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS`). Same source.

### Outer-loop pattern: one story per fresh session (Inference, built from the confirmed flags)

```bash
#!/usr/bin/env bash
# .workflow/scripts/autopilot.sh <lane> : run stories one after another, fresh context each time
set -uo pipefail
unset ANTHROPIC_API_KEY                       # stay on the subscription
export CLAUDE_CODE_RETRY_WATCHDOG=1           # wait out 429/529 and usage-limit resets (§4)
caffeinate -imsu -w $$ &                      # keep the Mac awake while this script lives (§6)
while story=$(.workflow/scripts/claim-next-story.sh); do   # atomically claims a Linear Todo, prints ABC-123
  claude -p "/autopilot-story $story" -w "$story" -n "auto-$story" \
    --permission-mode auto --permission-prompts none --max-turns 300 \
    --output-format stream-json --verbose \
    | tee ".workflow/autopilot/$story.jsonl" \
    | jq -rj 'select(.type=="assistant") | .message.content[]? | select(.type=="text") | .text + "\n"'
  jq -e 'select(.type=="result") | select(.is_error|not)' ".workflow/autopilot/$story.jsonl" >/dev/null \
    || echo "$story failed" >> .workflow/autopilot/failures.log
done
```

- **Single-invocation alternative (Confirmed it works with `-p`):** `claude -p "/goal ABC-123 is merged and Linear shows Done, or stop after 60 turns"`.
- **Viewing live:**
  - **Inference.** Run the script in a herdr pane. The `stream-json` + `jq` tail shows Claude's text as it arrives, and `tee` keeps the full log.
  - **Confirmed.** `claude --bg` sessions can be watched with `claude attach <id>`, `claude logs <id>`, and `claude agents`. `claude agents --json --all` exposes `state` (`working|blocked|done|failed|stopped`) and `waitingFor`. Source: https://code.claude.com/docs/en/agent-view.md#read-session-state-from-a-script
    - `--bg` "can't be combined with `-p`".
    - Background sessions get no usage-limit wait (§4).
    - Agent view is a research preview.

**Verdict + recommended approach:** possible, and the most robust driver.

1. Write a new `/autopilot-story` command: stages 07–10 with no HARD STOPs and no user questions. It ends with an auto-merge and a Linear update.
2. Write a plain bash loop that calls `claude -p` once per story with the flags above.
3. Run three loops (lanes) in three herdr panes.
4. Use a claim step with an atomic lock so lanes don't pick the same story.

---

## 4. Usage and rate limits

- **Interactive session (Confirmed, https://code.claude.com/docs/en/interactive-mode.md#wait-for-a-usage-limit-to-reset):**
  - When a claude.ai limit stops Claude mid-task, Claude Code "waits in the open session and continues the task on its own after the limit resets". This is on by default (`autoContinueAtUsageLimit`, default `true`, user or managed scope, v2.1.234+).
  - The footer shows `Usage limit reached · limit resets 3:45pm` / `Continuing automatically at 3:45pm`.
  - It doesn't wait when:
    - **Repeated hits:** after three automatic continuations it stops (`Automatic continue stopped after repeated usage-limit hits`).
    - **Long reset:** the reset is more than 24 hours away, which covers most weekly limits.
    - **Long sleep:** the Mac slept more than about 30 minutes across the reset. The session then shows `Press enter to continue`, so it needs a human.
    - **Unsupported session types:** `-p` runs, background sessions, and API-key billing never get the wait.
  - It continues the task but "still asks for permissions as usual". A wrap-up allowance can let Claude finish a step past the 5-hour limit (`Usage limit reached · wrapping up`).
- **Error text (Confirmed, https://code.claude.com/docs/en/errors.md#youve-hit-your-session-limit):** `You've hit your session limit · resets 3:45pm`, `You've hit your weekly limit · resets Mon 12:00am`, and Opus- or Sonnet-only variants. Switching model families gets around model-specific limits only. A warning such as `You've used 85% of your session limit` appears beforehand.
- **`-p` and other unattended runs (Confirmed, https://code.claude.com/docs/en/errors.md#tune-retry-behavior and https://code.claude.com/docs/en/env-vars.md):**
  - **`CLAUDE_CODE_RETRY_WATCHDOG=1`:** "Set to `1` for unattended sessions. Keeps retrying `429` and `529`".
  - **`CLAUDE_CODE_RETRY_WATCHDOG_MAX_USAGE_LIMIT_WAIT_MS`** ("no cap" by default) is "the longest time … one request waits for your plan's usage limit, such as the session or weekly limit, to reset". So with the watchdog on, a request **waits for the reset**.
  - **`CLAUDE_CODE_RETRY_WATCHDOG_USAGE_LIMIT_RECHECK_MS`** (60000–10800000) polls for an early lift.
  - **Exceptions:** spend limits and exhausted usage credits end the retries.
- **Reset time exposed to scripts:**
  - **statusLine (Confirmed):** `rate_limits.five_hour.resets_at` and `rate_limits.seven_day.resets_at` are "Unix epoch seconds". They are present only for Pro/Max/Ultra after the first response. Source: https://code.claude.com/docs/en/statusline.md
  - **SDK stream (Confirmed):** `SDKRateLimitEvent` is `{"type":"rate_limit_event","rate_limit_info":{"status":"allowed"|"allowed_warning"|"rejected","resetsAt"?:number,"utilization"?:number,…}}`. `SDKUsageReport.rate_limits.limits[].resets_at` is ISO 8601. Source: https://code.claude.com/docs/en/agent-sdk/typescript.md
  - **Inference:** `-p --output-format stream-json` emits the same SDK message types, so a driver can read `resetsAt`.
- **Hooks:** `StopFailure` fires with `error: "rate_limit"` and `last_assistant_message: "API Error: Rate limit reached"`, but has no decision control, so use it for logging and alerts only. Source: https://code.claude.com/docs/en/hooks.md#stopfailure
- **`/goal`:** a usage limit *pauses* the goal, and it resumes if the session is waiting for the reset. Source: https://code.claude.com/docs/en/goal.md

**Verdict + recommended approach:** possible.

- **Driver:** use `-p` with `CLAUDE_CODE_RETRY_WATCHDOG=1`. Each request blocks until the 5-hour window resets, so no sleep logic is needed.
- **Fallback:** if a run still ends with `is_error`, have the driver read the last `rate_limit_event.rate_limit_info.resetsAt` from the log, `sleep` until then, and re-run with `--resume <session_id>`.
- **Weekly limit:** expect it to end the night; log it and stop.
- **Interactive sessions:** leave `autoContinueAtUsageLimit` on, and keep the Mac awake so the "slept > 30 min → Press enter" case never happens.

---

## 5. Built-in scheduling options (Confirmed unless marked)

| Option | Runs where | Fit as an overnight local driver |
| - | - | - |
| `/loop [interval] [prompt]` (`CronCreate`/`CronList`/`CronDelete`; self-paced via `ScheduleWakeup`, 1 min–1 h) | Inside the open session | Poor. It keeps **one** session (one context) running, fires only between turns, and can't run `/clear`. Recurring tasks expire after 30 days. A `.claude/loop.md` replaces the default prompt. Source: https://code.claude.com/docs/en/scheduled-tasks.md |
| `/goal <condition>` | Inside the session or `-p` | Good **per story** (a turn-by-turn evaluator). Not a backlog driver across fresh contexts. Source: https://code.claude.com/docs/en/goal.md |
| `claude --bg "…"` + `claude agents` / `attach` / `logs` / `stop` / `respawn` | Local supervisor process | Usable. Sessions survive sleep and closing the terminal, move into a worktree before editing, and report `state` via `--json`. But it is a research preview, has no usage-limit wait, can't be combined with `-p`, and needs workspace trust. Source: https://code.claude.com/docs/en/agent-view.md |
| Desktop scheduled tasks | Desktop app, local | Only "while the app is open and your computer is awake". "Closing the laptop lid still puts it to sleep." Permission mode is per task. Source: https://code.claude.com/docs/en/desktop-scheduled-tasks.md |
| Cloud scheduled tasks (`/schedule`, formerly routines) | Anthropic cloud, fresh clone | Minimum interval 1 hour. Has no local files, herdr, or Agent 37/Modal scripts. Research preview. Source: https://code.claude.com/docs/en/routines.md |

**Verdict + recommended approach:** none of the built-ins is a better local backlog driver than a shell loop.

- **Use `/goal`** inside each `-p` story run if you want an evaluator-checked completion condition.
- **Use `claude --bg`** only if you prefer agent view to herdr panes. Note that it lacks the usage-limit wait unless the watchdog env var reaches the supervisor-spawned process (**Not found** in the docs).
- **Use cloud tasks** only for a non-local morning summary.

---

## 6. macOS: keeping the Mac awake

- **`caffeinate` (Confirmed, `man 8 caffeinate`, local macOS 27.0):**
  - `-d` prevents display sleep.
  - `-i` prevents idle system sleep.
  - `-m` prevents disk idle sleep.
  - `-s` prevents system sleep, and "is valid only when system is running on AC power".
  - `-u` declares the user active (5 s default timeout).
  - `-w pid` holds the assertions until that PID exits, and "is ignored when used with utility option".
  - So `caffeinate -dimsu -w <driver-pid> &` works. So does wrapping the driver: `caffeinate -dimsu ./autopilot.sh`.
- **`pmset` (Confirmed, `man 1 pmset`):**
  - `pmset -c sleep 0` disables the system sleep timer on charger (`-c`; `-b` battery, `-a` all). It must run as root.
  - `pmset -g assertions` shows who holds sleep assertions.
  - The man page notes "processes may dynamically override these power management settings by using I/O Kit power assertions… See caffeinate(8)".
  - `pmset noidle` is "deprecated in favor of caffeinate(8)".
  - **Not found in the man page:** `disablesleep`, which is often quoted for lid-closed sleep prevention. It is undocumented, so don't rely on it.
- **Lid closed (closed-display, or clamshell):**
  - **Confirmed:** Apple says "If the display is connected to a Mac laptop computer with a closed lid, make sure that the Mac is connected to power and using an external keyboard and mouse." Source: https://support.apple.com/en-us/102501
  - **Confirmed:** Anthropic's Desktop docs say that even with Keep-awake on, "Closing the laptop lid still puts it to sleep." Source: https://code.claude.com/docs/en/desktop-scheduled-tasks.md
  - **Inference:** without an external display, power, and an input device, closing the lid sleeps the Mac regardless of `caffeinate`.
  - **Confirmed:** the System Settings toggle is Battery → Options → "Prevent automatic sleeping on power adapter when the display is off". Source: https://support.apple.com/guide/mac-help/set-sleep-and-wake-settings-mchle41a6ccd/mac
- **Why it matters (Confirmed):** an interactive usage-limit wait needs Enter after a sleep of more than 30 minutes (§4). Background sessions survive sleep but don't progress during it (https://code.claude.com/docs/en/agent-view.md).

**Verdict + recommended approach:** possible.

1. Leave the lid **open** (display may sleep), on AC power.
2. Start the driver under `caffeinate -imsu` (add `-d` only if you want the screen on).
3. Optionally set `sudo pmset -c sleep 0` once.
4. Run closed-lid only with an external display, power, and keyboard/mouse.

---

## 7. GitHub self-merge for a solo developer

- **`gh pr merge` (Confirmed, https://cli.github.com/manual/gh_pr_merge):**
  - `--auto`: "Automatically merge only after necessary requirements are met".
  - `-s`/`--squash`.
  - `-d`/`--delete-branch`: "Delete the local and remote branch after merge".
  - `--match-head-commit <SHA>` guards against merging a commit nobody tested.
  - `--admin` bypasses requirements. Don't use it.
  - With a merge queue: "If required checks have not yet passed, auto-merge will be enabled."
- **Auto-merge (Confirmed, https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/incorporating-changes-from-a-pull-request/automatically-merging-a-pull-request):**
  - "Auto-merge merges a pull request automatically after all required reviews and status checks pass."
  - "Before you use auto-merge, it must be enabled for the repository." Use `gh repo edit --enable-auto-merge --delete-branch-on-merge` (https://cli.github.com/manual/gh_repo_edit).
  - "The option to enable auto-merge is shown only on pull requests that cannot be merged immediately", for example while required status checks are pending.
  - It is available on private repos with GitHub Pro, Team, or Enterprise, and on public repos with Free.
  - It is disabled if someone without write access pushes or changes the base branch.
  - **Inference:** with no required checks, `--auto` has nothing to wait for. The PR may merge immediately or `gh` may refuse to enable auto-merge, so the protection rule is essential.
- **Self-approval (Confirmed):** "Pull request authors cannot approve their own pull requests." Source: https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/reviewing-changes-in-pull-requests/approving-a-pull-request-with-required-reviews
  - So a "required approvals ≥ 1" rule blocks a solo developer's agent forever. The agent pushes as you, so you can't approve either. The classifier also soft-blocks `Self-Approval` (§2).
- **Rules to use (Confirmed, https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-rulesets/available-rules-for-rulesets and https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches):** a ruleset or branch protection on `main` with:
  - "Require a pull request before merging" with **0** required approvals. The doc says a PR "doesn't have to be approved, only opened".
  - "Require status checks to pass" with your CI job names. Optionally add "Require branches to be up to date before merging" (strict). A check passes with "a `successful`, `skipped`, or `neutral` status".
  - "Block force pushes" and "Restrict deletions" (both on by default).
  - Leave the bypass list empty.
  - Availability: rulesets and protected branches are on public repos with Free, and on private repos with Pro, Team, or Enterprise Cloud.
- **Classifier interaction (Confirmed, local `claude auto-mode defaults`):** `Merge Without Review` exempts `gh pr merge --auto` only "on a repo with required-reviews branch protection". With 0 required reviews, the classifier may treat the repo as unprotected and block. Clear it by naming the action in the run prompt ("merge this PR without human review once required CI passes"), or with a user-scope `autoMode.allow` entry, for example: "Running `gh pr merge <n> --squash --auto --delete-branch` on the PR Claude opened in this session, in repos under github.com/<owner>, is allowed: solo developer, required status checks are server-enforced". A narrow `permissions.allow` rule such as `Bash(gh pr merge * --squash --auto --delete-branch)` would resolve before the classifier. That it counts as "narrow" is an **Inference**.

**Verdict + recommended approach:** possible.

1. Enable auto-merge and delete-on-merge on the repo.
2. Add a ruleset on `main`: PR required, 0 approvals, required status checks (strict), block force pushes and deletions, no bypass actors.
3. Have the agent run `gh pr merge <n> --squash --auto --delete-branch --match-head-commit <sha>`. GitHub, not Claude, enforces CI.
4. Update the Stage 10 "user approves merging" gate in autopilot mode.
5. Add a matching `autoMode.allow` line to `~/.claude/settings.json`.

---

## Recommended autopilot architecture

1. **One-time user setup:** put `{"permissions":{"defaultMode":"auto","denyInsteadOfPrompting":true},"autoMode":{"allow":["$defaults","<gh pr merge --auto rule>","<Linear status update rule>"]}}` in `~/.claude/settings.json`. Trust the repo once interactively and approve its MCP servers.
2. **GitHub:** turn on auto-merge and delete-on-merge. Add a ruleset on `main`: PR required, 0 approvals, required CI checks, no force push or deletion, empty bypass list.
3. **New kit command `/autopilot-story <ID>`:** stages 07→10 for one story with no HARD STOPs and no questions. It finishes with `gh pr merge --squash --auto --delete-branch --match-head-commit`, a Linear comment, a status update, and `.workflow/autopilot/<ID>.done`.
4. **New `.workflow/scripts/autopilot.sh <lane>`:** a bash loop of `claim-next-story.sh` (Linear Todo → In Progress, with an flock'd local lock), then `claude -p "/autopilot-story $ID" -w $ID --permission-mode auto --permission-prompts none --max-turns 300 --output-format stream-json --verbose | tee log | jq`. Each story gets a fresh context.
5. **Run it:** use three herdr panes, one per lane, so you can watch live. Start them under `caffeinate -imsu -w <pid>`, lid open, on AC power.
6. **Environment:** `unset ANTHROPIC_API_KEY` and set `CLAUDE_CODE_RETRY_WATCHDOG=1` so `-p` waits out 5-hour resets. On `is_error`, read `rate_limit_event.resetsAt`, sleep, then `--resume`. Stop the lane on a weekly limit.
7. **Inside each story:** optionally wrap the work in `/goal "<ID> PR merged and Linear Done, or stop after N turns"`. Keep `stage-gate.sh` (exit 2 holds in every mode). Notification and StopFailure hooks push alerts (ntfy) for failures.
8. **Morning review:** `failures.log`, the per-story `.jsonl` logs, `/permissions` → Recently blocked, and merged PRs. Remove leftover `-p` worktrees with `git worktree remove` (with `unlock` first if needed).
9. **Don't use** a cross-story Stop-hook chain in one interactive session, `/loop` as the driver, or `bypassPermissions` on the Mac (keep that for the Agent 37 VM).
