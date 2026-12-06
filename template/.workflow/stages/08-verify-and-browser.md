# Stage 8: Automated Verification, Live Preview, Screenshots & Review Checkpoint

- **Model / Effort:** `sonnet` / `medium` *(use `opus` / `high` only if debugging a stubborn root cause)*
- **Safety Lock:** `code_locked_to_ticket`
- **Context Target:** < 35%
- **Use:** `obra/superpowers` (`verification-before-completion`, `systematic-debugging`), `Claude in Chrome` / Chrome DevTools MCP / Playwright CLI, optional `/autoresearch:debug` or `/autoresearch:fix` ONLY for stubborn failures
- **Keep Out:** New features outside this story

## Steps

1. **Full automated verification (`verification-before-completion`):** tests, typecheck, lint, production build from `CLAUDE.md` §8. Paste **fresh** output; never claim green from memory. Failures → `systematic-debugging` (explain the root cause in plain English first).
2. **Live preview on this story's port:** start the dev server in the background with the story's `port` (from `.workflow/stories/<TICKET>.json`), e.g. `npm run dev -- --port <port>`, and print **http://localhost:<port>** prominently. (Each parallel story has its own port, so they never clash.)
3. **Browser inspection** (`claude --chrome` / Chrome DevTools MCP; Playwright CLI headless on VMs):
   - Walk through **every Acceptance Criterion**.
   - **Mobile (375px)** and **desktop (1440px)** against `DESIGN.md`; all 4 states **Default, Loading, Empty, Error**.
   - Console and Network: zero uncaught errors, zero unexpected 4xx/5xx, no WebGL warnings (if 3D).
   - Domain citations and disclaimers render correctly.
   - *(Docker/real DB/Android → Agent 37; GPU → Modal via `/offload`, interactive only.)*
4. **Screenshots** (UI stories): `docs/screenshots/<TICKET>/desktop.png` (1440px) and `mobile.png` (375px), plus one per important state if useful (`empty.png`, `error.png`). Playwright CLI: `playwright-cli screenshot --filename=docs/screenshots/<TICKET>/desktop.png --full-page`; Chrome DevTools MCP: `take_screenshot` with `filePath`, `fullPage: true`.
5. **Fix defects:** reproduce → test → fix → re-verify. Each failed round: `.workflow/scripts/story.sh set attempts+1`.
6. **Review Checkpoint** (UI stories; non-UI stories write a short version without the taste checklist): write `docs/reviews/<TICKET>.md` from `.workflow/templates/review-checkpoint.md`: what was built, the preview URL + exact click path, what was verified automatically, the human-taste checklist tailored to this story, screenshots, open assumptions for this ticket (`python3 .workflow/scripts/wf.py assumptions --stage <TICKET> --open`). Present it in chat with the link.

## Exit Gate (HARD STOP)
- Wait for the user's review. Apply feedback (repeat steps 1–6 as needed). When they approve, set `Approved: yes` in the checkpoint.
- Leave the dev server running for them if they want to keep looking; otherwise stop it.
- Tell the user: `/advance` (→ Stage 9 review & security), `/clear`, `/model opus`, `/next`.
