# Stage 1b: Grilling, Constitution & Technology-Agnostic Spec

- **Model / Effort:** `opus` / `high`
- **Claude Mode:** **Plan Mode (`Shift+Tab`)** during Q&A; Normal Mode only to write Spec-Kit files (hook locks app code)
- **Safety Lock:** `docs_only`
- **Context Target:** < 35%
- **Use:** `mattpocock/skills` (`/grill-with-docs` or `/grill-me`), `github/spec-kit` (`specify init`, `/speckit-constitution`, `/speckit-specify`, `/speckit-clarify`), `Linear MCP`
- **Keep Out:** `BMAD-METHOD`, `Context7`, `OpenDesign`, `obra/superpowers`, tech-stack selection

## Steps

1. **Start Linear Ticket:**
   - Move `stage_tickets["01b-grill-and-spec"]` to **In Progress**.
2. **Grill Requirements in Small Batches (Plan Mode):**
   - Read `task.txt`, `docs/research/domain/DOMAIN_PRIMER.md`, `docs/research/domain/SOURCES.md` (and `CODEBASE_MAP.md` if existing project).
   - Run `/grill-with-docs` (or `/grill-me`). Interrogate the user in **small batches (3–5 questions)** covering:
     - Core user journeys & target audience
     - Domain rules in scope vs. explicitly out of scope (non-goals)
     - Provenance/citation display & disclaimers (e.g., non-legal-advice notice if applicable)
     - Edge cases, error scenarios, and success criteria
   - **Beginner Rule:** Briefly explain any technical or product term in 1 plain-English sentence alongside each question.
   - Do **NOT** propose frameworks, libraries, or code.
3. **Initialize Spec-Kit & Write Constitution** *(only after user confirms Q&A is complete)*:
   - Run `specify init --here --ai claude` if `.specify/` is not initialized yet.
   - Run `/speckit-constitution` locking core principles: target platform/constraints, strict typing, shift-left TDD, small atomic commits, zero-hallucination provenance linked to `docs/research/domain/SOURCES.md`, disclaimers, mechanical stage-gate rule, and `AI_USAGE.md` audit trail.
4. **Write & Clarify Technology-Agnostic `spec.md`:**
   - Run `/speckit-specify` synthesizing `task.txt`, `DOMAIN_PRIMER.md`, `SOURCES.md`, and the user's grill answers into a strictly **technology-agnostic** `spec.md` with user journeys, cited rules, edge cases, non-goals, and testable acceptance criteria.
   - Run `/speckit-clarify` to eliminate every `[NEEDS CLARIFICATION]` marker and remove any leaked tech choices.

## Exit Gate (HARD STOP)
- Do NOT suggest a tech stack or start Stage 2.
- Present a crisp plain-English summary of `spec.md` (scope, non-goals, key user flows).
- Tell the user to review `spec.md`, then run `/advance`, `/clear`, and `/next` for Stage 2.
