# Stage 5: Verification Checklist, Vertical Story Slicing & Linear Sync

- **Model / Effort:** `sonnet` / `medium`
- **Safety Lock:** `docs_only`
- **Context Target:** < 35%
- **Use:** `github/spec-kit` (`/speckit-checklist`, `/speckit-tasks`, `/speckit-analyze`), `mattpocock/skills` (`to-tickets` if helpful), `Linear MCP`
- **Keep Out:** `BMAD-METHOD`, `obra/superpowers`, application code

## Steps

1. **Start Linear Ticket:**
   - Move `stage_tickets["05-stories-and-linear"]` to **In Progress**.
2. **Pre-Implementation Checklist:**
   - Run `/speckit-checklist` covering spec completeness, domain source traceability (`docs/research/domain/SOURCES.md`), runtime/platform limits, and accessibility (`DESIGN.md`).
3. **Break Plan Into Small Vertical-Slice Stories:**
   - Run `/speckit-tasks` breaking `specs/<feature>/plan.md` + `DESIGN.md` into small, independently testable vertical-slice stories:
     - **Story 0:** Repo scaffold (or brownfield CI/linter/test hardening), `.env.example`, platform config (`wrangler.jsonc` etc.), `CLAUDE.md` Section 6 tech commands, and `AI_USAGE.md` Stages 1–5 audit entries.
     - **Story 1..N:** Small end-to-end slices (each completable in a single session under 35% context!).
     - Every story MUST include: explicit **Acceptance Criteria**, **Dependencies**, **UI states covered (`DESIGN.md`)**, and exact **Domain Source Citations** it implements.
4. **Cross-Artifact Consistency Audit:**
   - Run `/speckit-analyze` across `spec.md`, `plan.md`, `DESIGN.md`, and `tasks.md` to eliminate contradictions, missing requirements, or unmapped acceptance criteria. Fix discrepancies in place.
5. **User Review BEFORE Linear Sync:**
   - Present the Story list (titles + 1-line plain-English summaries + dependencies) to the user for quick approval.
6. **Sync Approved Stories to Linear:**
   - Using `Linear MCP`, create one Linear issue per story in the project backlog, preserving dependencies and copying Acceptance Criteria verbatim into each ticket description.
   - Do **NOT** move any implementation ticket to *In Progress* or write code.

## Exit Gate (HARD STOP)
- List all created Linear story IDs (starting with Story 0).
- Tell the user to run `/advance` (which unlocks Stage 6's `code_locked_to_ticket` mode!), then `/clear`, and `/next` to start **Story 0**.
