# Stage 3: Architecture & Technical Design

- **Model / Effort:** `opus` / `high`
- **Safety Lock:** `docs_only`
- **Context Target:** < 35%
- **Use:** `github/spec-kit` (`/speckit-plan`), platform skills (`cloudflare/skills` + MCP, `threejs-skills` ONLY if in spec), `Linear MCP`
- **Keep Out:** `obra/superpowers`, UI generators, `OpenDesign`, scaffolding/code

## Steps

1. **Start Linear Ticket:**
   - Move `stage_tickets["03-architecture"]` to **In Progress**.
2. **Produce Technical Architecture (`plan.md`):**
   - Read `specs/<feature>/spec.md`, `.specify/memory/constitution.md`, `docs/research/tech/TECH_RESEARCH.md` (and `CODEBASE_MAP.md` if existing project).
   - Run `/speckit-plan` locking in:
     - Exact framework, strict TypeScript/language setup, and hosting bindings (e.g., Cloudflare Workers/Pages/D1/R2/KV).
     - **Pure deterministic domain logic boundary:** Strictly separate core business/domain rules from UI and I/O so every rule can be unit-tested with direct provenance links.
     - Data schemas, API contracts, auth/rate-limit boundaries (if applicable), and error-handling strategy.
     - **Remote Compute Offload Boundary (if `compute_profile` is enabled):** Explicitly separate dev/build-time offload (**Agent 37** VMs/Docker/Android or **Modal** asset/render pipelines) from runtime GPU services (e.g., Cloudflare/Vercel frontend calling a scale-to-zero **Modal** `@modal.fastapi_endpoint` + `modal.Volume`), including cost caps and cleanup guarantees.
     - Testing strategy (unit, integration, E2E) and folder structure.
3. **Write Architecture Decision Records (`docs/adr/`):**
   - Create 3–5 concise ADRs (`docs/adr/001-*.md`, etc.) explaining *why* each major choice won over alternatives.
   - **Plain-English ADR note:** Start each ADR with a 2-sentence plain-English summary so the user can review it effortlessly.

## Exit Gate (HARD STOP)
- **CRITICAL REMINDER:** Even if the user says *"the plan is fine"* or *"looks good"*, **DO NOT write application code or jump to Stage 6!** **Stage 4a (OpenDesign UI/UX)** MUST happen next!
- Summarize `plan.md` and the ADRs clearly.
- Tell the user: *"Give me any feedback to refine the architecture. When you're completely happy, run `/advance` to lock it in, then `/clear` and `/next` for **Stage 4a: OpenDesign UI/UX**."*
