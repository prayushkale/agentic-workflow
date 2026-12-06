# Stage 4b: Stitch Screen Mocks (Gemini 4 Neon High) & Asset Generation (`fal.ai` / `forma`)

- **Model / Effort:** `opus` / `high`
- **Safety Lock:** `docs_only` (app code locked; `DESIGN.md`, `docs/research/ux/**`, `docs/research/assets/**`, Stitch MCP, `fal.ai` MCP, `forma-mcp`, and remote asset renders via `.workflow/scripts/modal-run.py` / `agent37-run.py` are ALLOWED!)
- **Context Target:** < 35%
- **Use:** `Google Stitch MCP`, `fal.ai MCP` (2D images, illustrations, icons, textures, video, audio, AI 3D), `forma-mcp` (`wrong-nebula/forma` for fast local parametric 3D models if needed), **Modal GPU** (`.workflow/compute-offload.md` for Blender Cycles / photoreal 3D / video renders when needed), `Linear MCP`
- **Keep Out:** `obra/superpowers`, `src/` application code, package installs

## Steps

1. **Update Linear FIRST:**
   - Move `stage_tickets["04b-ui-ux-stitch-and-assets"]` to **In Progress** via `Linear MCP`.
   - Confirm Stage 4a (`DESIGN.md` + approved OpenDesign system) is committed.
2. **Stitch Screen Generation — Live Link & Model Quality Rule:**
   - Read `DESIGN.md` and `docs/research/references/REFERENCES.md` so Stitch inherits the **exact** approved OpenDesign tokens and user references.
   - **CRITICAL STITCH MODEL RULE (Never Settle for Gemini 3.8 Flash!):**
     1. Inspect the Stitch MCP tool schema before calling generation tools.
     2. Orchestrate prompts and structured design specs directly from **Claude Code** via Stitch MCP.
     3. Whenever Stitch exposes a model/effort parameter, explicitly select **Gemini 4 Neon (High Effort)** (never default to Gemini 3.8 Flash or low-tier Flash models).
     4. **If the Stitch MCP server does NOT expose a model override parameter and Stitch's web UI defaults to Gemini 3.8 Flash:** STOP immediately after creating the Stitch project, share the **clickable live Stitch URL**, and ask the user to switch the model selector in the Stitch Web UI to **Gemini 4 Neon (High Effort)** (or confirm if they prefer Claude Code Opus to generate the visual HTML/React prototype directly from `DESIGN.md`).
   - **Immediate Live-Link Rule:** As soon as the Stitch project is created, print the **clickable live Stitch URL** in chat AND comment it on the Stage 4b Linear ticket so the user can watch live! Also write it to `.workflow/preview.json` (`{"label": "Stitch", "url": "<url>"}`) for the status line.
3. **Generative Assets (`fal.ai` MCP & Best-Current-Tool 3D via `forma`):**
   - Check `spec.md` and `DESIGN.md` for required visual/3D assets (hero illustrations, custom icons, textures, 3D models/props).
   - **Tool Check Before Generating:**
     - **2D images, illustrations, textures, videos, audio, organic AI 3D:** Use **`fal.ai` MCP** (check model & estimated price first, get quick user confirmation for batch generations, save outputs in `docs/research/assets/` and log in `AI_USAGE.md`).
     - **Parametric / architectural / mechanical 3D models (`.glb`, `.obj`, `.step`):** Check if [`wrong-nebula/forma`](https://github.com/wrong-nebula/forma) (`forma-mcp`) is faster & cleaner than Blender/AI-3D, and confirm with the user before generating!
     - **Photorealistic Blender Cycles / GPU 3D renders, custom video/animation frames, or open-weight GPU media:** Offload to **Modal GPU** (`L40S` or `T4`) using `.workflow/compute-offload.md` / `/offload modal ...`, download finished assets into `docs/research/assets/`, verify sandbox termination, and log in `AI_USAGE.md`.
   - Record all generated assets + prompts + file paths in `docs/research/assets/ASSETS.md` and link them in `DESIGN.md` & `docs/research/INDEX.md`.
4. **Continuous Iterative Feedback Loop:**
   - Share the **live Stitch URL**, generated screen summaries, and generated asset previews.
   - Ask the user for feedback and iterate as many rounds as needed until every screen (and all 4 states: Default, Loading, Empty, Error) looks right.
   - Sync any finalized visual tweaks back into `DESIGN.md` so `DESIGN.md` stays the single source of truth.

5. **Review Checkpoint:** screenshots of every generated screen into `docs/screenshots/04b-ui-ux-stitch-and-assets/`, then `docs/reviews/04b-ui-ux-stitch-and-assets.md` from `.workflow/templates/review-checkpoint.md` (screens and states produced, assets with paths, what matches `DESIGN.md`, the human-taste checklist). Present it; set `Approved: yes` when the user approves.

## Exit Gate (HARD STOP)
- Do NOT write application code or jump to Stage 6!
- Once the user is completely satisfied:
  - Normal flow: tell them to run **`/advance`**, `/clear`, switch to `/model sonnet`, and run `/next` for **Stage 5 (Story Breakdown & Linear Sync)**.
  - Revisit flow (`return_stage` set): tell them to run **`/resume`** to commit, update Linear, and return cleanly to implementation.
