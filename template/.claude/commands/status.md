---
description: Show current workflow progress, safety locks, Linear tickets, revisit stack, git status, and exact next command
---

# Workflow Status Dashboard (`/status`)

1. Read `.workflow/state.json` and `.workflow/models.json`.
2. Run `git status --short` and `git rev-parse --abbrev-ref HEAD` via Bash.
3. Display a compact, easy-to-read dashboard:
   - **Project:** `<project_name>` (`new` or `existing` mode) | Deploy Target: `<deploy_target or undecided>`
   - **Compute Offload:** Agent 37 VM=`<compute_profile.needs_remote_cpu_vm>` (`<agent37_template or none>`) | Modal GPU=`<compute_profile.needs_remote_gpu>` (`<modal_gpu_tier or none>`)
   - **Current Stage:** `<current_stage>` (`<name>`)
   - **Revisit Stack:** `<return_stage or none>` (plus last revisit entry if any)
   - **Safety Hook Lock:** `<phase_mode>` (explain in 1 plain-English phrase what is locked/unlocked)
   - **Git Branch & Working Tree:** `<branch>` (`clean` or count of uncommitted files)
   - **Linear SDLC Board:** Active ticket + table of Stage 1–5 Linear ticket IDs
   - **Progress Checklist:** `[x]` completed, `[>]` current, `[ ]` upcoming
   - **Recommended Model:** `/model <model>` (`effort: <effort>`)
   - **Exact Next Action:** Suggest `/next`, `/advance`, `/resume`, `/revisit <stage>`, `/clear`, or `/bug`.
4. Do NOT modify any files.
