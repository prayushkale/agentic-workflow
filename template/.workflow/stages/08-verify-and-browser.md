# Stage 8: Automated Verification & Live Chrome Audit

- **Model / Effort:** `sonnet` / `medium` *(use `opus` / `high` only if debugging a stubborn root cause)*
- **Safety Lock:** `code_locked_to_ticket`
- **Context Target:** < 35%
- **Use:** `obra/superpowers` (`verification-before-completion`, `systematic-debugging`), `Claude in Chrome` (`claude --chrome` in a clean browser profile), optional `/autoresearch:debug` or `/autoresearch:fix` ONLY for stubborn failures
- **Keep Out:** New features outside the active Linear ticket

## Steps

1. **Full Automated Verification (`verification-before-completion`):**
   - Run the full suite from `CLAUDE.md` Section 6: unit/integration tests, typecheck, lint, and local production build/preview.
   - Paste **exact fresh command outputs**—never claim green tests from memory.
   - If anything fails, use `systematic-debugging` (explain root cause in plain English first; no shotgun patches).
2. **Live Interactive Chrome Inspection (`claude --chrome`):**
   - Start the local dev/preview server and inspect the running app in Chrome:
     - Walk through **every Acceptance Criterion** for `active_ticket` interactively.
     - Check **mobile (375px)** and **desktop (1440px)** layouts against `DESIGN.md`.
     - Verify all 4 UI states where applicable: **Default, Loading, Empty, Error**.
     - Inspect the browser **Console** and **Network** tabs: confirm zero uncaught errors, zero unexpected 4xx/5xx responses, and zero WebGL/3D warnings (if 3D is present).
     - Confirm domain citations and disclaimers render accurately.
   - *(If running on a headless Linux VM where Chrome GUI is unavailable, run Playwright headless checks with screenshots + console/network error assertions instead—or offload to an **Agent 37** `agent37-ubuntu` VM with XFCE + Firefox on port `6080` and share the signed URL!)*
   - *(For Docker Compose / real DB / Android 14 APK verification -> offload to **Agent 37** `vm` / `agent37-android`; for CUDA / Blender / GPU verification -> offload to **Modal** via `.workflow/compute-offload.md` / `/offload`, ensuring ephemeral cleanup!)*
3. **Fix Any Defects Found:**
   - Report defects with clear reproduction steps, write/update a test covering each defect, fix cleanly, and re-verify.

## Exit Gate (HARD STOP)
- Present clean automated test/build output + browser/responsive check summary (and screenshot paths if captured).
- Tell the user to run `/advance`, `/clear`, switch to `/model opus`, and run `/next` for Stage 9 (Review & Security Audit).
