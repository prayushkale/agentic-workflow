# Stage 2: Technical Research, Best-Current-Tool Discovery & Verdict

- **Model / Effort:** `opus` / `high`
- **Safety Lock:** `docs_only`
- **Context Target:** < 35%
- **Use:** `treg.to` (live benchmarks/docs, VM-safe), `Context7 MCP` (current library docs), `uditgoenka/autoresearch` (`/autoresearch:reason --domain software`), platform skills (`cloudflare/skills`, `vercel-labs/agent-skills`, `threejs-skills` ONLY if 3D is in `spec.md`), `Linear MCP`
- **Keep Out:** `OpenDesign`, `Stitch`, `obra/superpowers`, code generators, scaffolding

## Steps

1. **Update Linear FIRST:**
   - Move `stage_tickets["02-tech-research"]` to **In Progress** and add a "Started" comment via `Linear MCP`.
2. **Best-Current-Tool Discovery (Never Default Blindly to Legacy Tools!):**
   - Read `specs/<feature>/spec.md`, `.specify/memory/constitution.md` (and `CODEBASE_MAP.md` if existing project).
   - Identify every specialized capability needed by the spec (e.g., **3D asset generation**, **2D/video/audio asset generation**, **geospatial/GIS**, **PDF/document parsing**, **scraping**, **hosting & DB**, **auth**).
   - **Mandatory Modern-Tool Check:** Use `treg.to` and `Context7` to research the **latest lightweight, fast, agent-native / MCP-compatible tools** available right now instead of blindly falling back to slow legacy stacks:
     - *Example (3D modeling & rendering):* Compare [`wrong-nebula/forma`](https://github.com/wrong-nebula/forma) (`forma-mcp`, ~1.5 MB pure-Rust B-rep engine with millisecond zero-GPU renders) vs **`fal.ai` 3D models** vs **Blender Cycles on Modal GPU** (`L40S` / `.starmap()` render farm)!
     - *Example (2D/image/video/audio assets):* Prefer **`fal.ai` MCP** (user already has subscription) for quick single generations; use **Modal GPU** for custom/open-weight models (Flux, Wan2.1, Whisper, OCR, LoRA) or large batch runs.
     - *Example (Heavy CPU/VM/Docker/Android/GPU compute):* Consult `.workflow/compute-offload.md` to decide between local execution, **Agent 37** (`default` sandbox, `vm` for Docker/Compose/databases/Android 14/XFCE desktop, or `performance` for heavy builds), and **Modal** (NVIDIA GPUs, parallel `.starmap()` batch jobs, or scale-to-zero GPU backend endpoints paired with a Cloudflare/Vercel frontend).
   - Present a crisp plain-English comparison table (2–3 options per capability: speed, footprint, MCP support, cost, pros/cons) and **ask the user to confirm** which tools & hosting target (**Cloudflare** vs **Vercel** + GitHub CI/CD) to lock in.
3. **Research Runtime Constraints & Write `docs/research/tech/TECH_RESEARCH.md`:**
   - Using `treg.to` and `Context7`, verify current library versions, bundle limits, V8 isolate/serverless constraints, and database/storage options (e.g., Cloudflare D1/R2/KV vs static JSON vs Postgres).
   - Document chosen options, **Rejected Alternatives**, live doc URLs, and confirmed modern tools in `docs/research/tech/TECH_RESEARCH.md`.
4. **Adversarial Stress-Test:**
   - Run `/autoresearch:reason --domain software` to challenge the proposed stack against runtime constraints, cold starts, mobile performance, and `spec.md`.
   - Append an **Adversarial Verdict** section to `TECH_RESEARCH.md`.
5. **Update Index, State & Linear:**
   - Update `docs/research/INDEX.md`, set `deploy_target` in `.workflow/state.json` (`"cloudflare"` or `"vercel"`), and update `compute_profile` in `.workflow/state.json` if Agent 37 VM or Modal GPU compute was selected.
   - Post a checkpoint comment on the Stage 2 Linear ticket summarizing the chosen stack and modern tools.

## Exit Gate (HARD STOP)
- Do NOT write `plan.md`, install tools, or scaffold code yet.
- Walk the user through the proposed stack & tool choices in plain English, refine based on any feedback, and wait for `/advance`, `/clear`, and `/next` for Stage 3.
