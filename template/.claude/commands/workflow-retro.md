---
description: Self-review of the WORKFLOW KIT (not the product) - what broke, stalled or prompted needlessly, and concrete kit improvements to bring back to the kit repo
argument-hint: "[optional: since <date> or a stage range]"
---

# Workflow Retrospective (`/workflow-retro`)

Run after Stage 5, after release, after an autopilot night, or whenever the workflow felt clumsy. The target is the **kit** (commands, hooks, stage files, scripts), not the product's code.

1. **Gather evidence** (read-only; delegate big log reads to a subagent):
   - `.workflow/friction.log` (one line per friction, written during `/advance` and autopilot runs)
   - `.workflow/notifications.log`: how often Claude waited for the user and for what (`permission` events = prompts that interrupted work)
   - `.workflow/autopilot/logs/*.jsonl`: `result` lines with errors, parked stories and why, blocked actions, usage-limit waits
   - `git log --oneline` since `$ARGUMENTS` (or the last retro): reverts, "fix workflow" commits, repeated conflicts
   - `docs/ASSUMPTIONS.md`: assumptions marked `wrong` (where the workflow let a wrong guess through)
   - `state.json` `revisit_history`: stages that had to be revisited, and why
2. **Classify** each finding: *broke* (a step failed), *stalled* (waiting with nothing to do), *prompted* (needless permission/approval interrupt), *confusing* (instruction unclear or missing), *slow* (took far longer than it should).
3. **Propose kit improvements**: for each, the kit file to change (`.claude/commands/…`, `.claude/hooks/…`, `.workflow/stages/…`, `.workflow/scripts/…`, `install.sh`), the concrete change, and the evidence. Prefer the smallest change that prevents the problem from happening again. At most 10, ranked by pain removed.
4. Write `docs/workflow-retro/<YYYY-MM-DD>.md` with: what went well (keep), findings table, proposed changes, and a ready-to-paste prompt for the kit repo: *"In the agentic-workflow kit repo, implement these improvements: …"*.
5. Commit with `.workflow/scripts/commit-state.sh "docs(retro): workflow retro <date>" docs/workflow-retro` and tell the user: open the kit repo (`python3 .workflow/scripts/wf.py version` shows its path), paste the prompt, then `install.sh <this project> --upgrade` brings the improvements back here.
