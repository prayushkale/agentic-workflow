---
description: Offload heavy CPU/VM (Agent 37) or GPU/batch (Modal) tasks automatically with guaranteed cleanup
argument-hint: "[agent37|modal|auto] <task description, e.g. 'render scene.blend on L40S' or 'run docker compose tests'>"
---

# Remote Compute Offload (`/offload`)

Follow these steps strictly:

1. Read **ONLY** `.workflow/compute-offload.md` and `.workflow/state.json` (keep context under 35%).
2. Inspect the requested workload (`$ARGUMENTS`) and pick the optimal host from `.workflow/compute-offload.md`:
   - **Agent 37** (`default`, `vm` with `agent37-ubuntu` / `agent37-android`, or `performance` dedicated CPU) for full Linux VMs, Docker/Compose/`buildx`, databases, Android 14 testing, XFCE desktop/browser debugging, or sustained heavy CPU compiles/tests.
   - **Modal** (`T4` / `L4` / `L40S` / `A100` / `H100` / `B200` or parallel `.starmap()`) for Blender Cycles 3D rendering, CUDA/PyTorch/ML inference, video/FFmpeg pipelines, OCR/Whisper/embeddings, or massively parallel batch sweeps.
   - *(Note in 1 plain-English sentence why this host/tier was chosen, and mention if `fal.ai` MCP or `wrong-nebula/forma` would be even faster/cheaper.)*
3. **Check Auth First (Zero Cost):**
   - Agent 37: `python3 .workflow/scripts/agent37-run.py --check`
   - Modal: `uv run --with modal .workflow/scripts/modal-run.py --check`
   - If credentials are missing, tell the user the exact 1-line setup command and STOP.
4. **Respect Cost & Stage Gates:**
   - Ask for quick confirmation before launching high-tier GPUs (`A100+`), >10 parallel containers, persistent `--keep` VMs, or `modal deploy`.
   - In `docs_only` mode (Stages 0–5), save returned outputs ONLY under allowed paths (`docs/research/assets/`, `docs/research/tech/`).
5. **Execute, Pull Artifacts Back & Verify Cleanup:**
   - Run via `.workflow/scripts/agent37-run.py` or `uv run --with modal .workflow/scripts/modal-run.py` (or a scoped Modal script for multi-container `.starmap()`).
   - If launching an interactive Agent 37 desktop/Android/preview port, immediately print the clickable signed URL.
   - Confirm the ephemeral instance/sandbox was deleted/terminated (or has `auto_sleep` + `auto_delete` enabled if `--keep` was requested).
   - Summarize the returned output, local artifact paths, and duration, and log non-trivial runs in `AI_USAGE.md`.
