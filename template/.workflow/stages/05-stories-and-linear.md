# Stage 5: Verification Checklist, Vertical Story Slicing, Dependency Graph, Waves & Linear Sync

- **Model / Effort:** `sonnet` / `medium`
- **Safety Lock:** `docs_only`
- **Context Target:** < 35%
- **Use:** `github/spec-kit` (`/speckit-checklist`, `/speckit-tasks`, `/speckit-analyze`), `mattpocock/skills` (`to-tickets` if helpful), `Linear MCP`
- **Keep Out:** `BMAD-METHOD`, `obra/superpowers`, application code

The goal is not just a list of stories but a plan that lets **as many stories as possible be built at the same time** (parallel Story Sessions or autopilot lanes).

## Steps

1. **Start Linear Ticket:** move `stage_tickets["05-stories-and-linear"]` to **In Progress**.
2. **Pre-Implementation Checklist:** run `/speckit-checklist` covering spec completeness, domain source traceability (`docs/research/domain/SOURCES.md`), runtime/platform limits, and accessibility (`DESIGN.md`).
3. **Slice Into Small Vertical Stories (`/speckit-tasks`):**
   - **Story 0:** scaffold (or brownfield CI/linter/test hardening), `.env.example`, platform config, the app shell/layout every screen shares, shared types/DB schema skeleton, `CLAUDE.md` §8 commands, `AI_USAGE.md` Stages 1–5 entries.
   - **Story 1..N:** small end-to-end slices, each completable in one session under 35% context.
   - Every story MUST include: **Acceptance Criteria**, **Dependencies** (`depends_on`: only true "can't start before X is merged" links), **Touches** (file globs it will create or change, e.g. `src/routes/settings/**`), **UI** (`true` if a human should look at it), **UI states covered (`DESIGN.md`)**, and exact **Domain Source Citations**.
4. **Design for Parallelism (explain this to the user in plain English):**
   - Two stories can run at the same time only when neither depends on the other AND their `touches` don't overlap. Shared hot spots (DB schema, router table, global layout, design tokens, shared types) cause merge conflicts, so either put them in Story 0, or give them to one small "plumbing" story that others depend on.
   - Prefer many independent leaf stories over long chains. Split a story when only part of it is shared.
5. **Write the Backlog & Waves:**
   - Write `.workflow/backlog.json` (format: `.workflow/templates/backlog.example.json`) with every story in order: `ticket` (fill in after step 8), `title`, `slug`, `depends_on`, `touches`, `ui`.
   - Run `python3 .workflow/scripts/wf.py waves --write` and show the wave plan (Wave 1 = Story 0 alone; later waves = stories buildable side by side). If waves are long and thin, restructure (step 4) and re-run.
6. **Cross-Artifact Consistency Audit:** `/speckit-analyze` across `spec.md`, `plan.md`, `DESIGN.md`, `tasks.md`; fix contradictions or unmapped acceptance criteria in place.
7. **User Review BEFORE Linear Sync:** present the stories (title + 1-line summary), the dependency graph, and the waves ("up to N stories at a time"). Iterate until approved. Log any assumption (e.g. "settings can ship without auth") in `docs/ASSUMPTIONS.md`.
8. **Sync to Linear:**
   - One issue per story in the project backlog: description with plain-English summary, Acceptance Criteria verbatim, touches, UI flag; assignee `me`; label `agent: claude`.
   - Add "blocked by" relations for every `depends_on` link.
   - Write the real ticket IDs into `.workflow/backlog.json` (and `tasks.md`), then re-run `python3 .workflow/scripts/wf.py waves --write`.
   - Do **NOT** move any implementation ticket to *In Progress* or write code.

## Exit Gate (HARD STOP)
- List all created Linear story IDs by wave (starting with Story 0) and the maximum parallelism.
- Tell the user to run `/advance` (unlocks Stage 6, Story 0), then `/clear` and `/next`.
