# Remote Compute Offload Playbook (`Agent 37` + `Modal`)

> **Progressive disclosure:** Load this playbook ONLY when the user requests remote VM/GPU compute OR when the project/repo requires heavy CPU, full Linux VM, Docker/Android, GPU rendering, or massive parallel batch compute.

## 1. When to Trigger Automatically (No User Prompt Needed!)

Trigger this playbook and propose an offload whenever **either**:
1. **The user explicitly asks** for an Agent 37 sandbox/VM, Modal GPU, cloud render, or heavy offload (or runs `/offload`).
2. **The repository or active stage shows a heavy-compute signal:**
   - **GPU / 3D / ML signals -> Modal:** `.blend` / `bpy` (Blender Cycles), `torch` / `cuda` / `diffusers` / `vllm` / `sglang`, 3D Gaussian Splatting / photogrammetry, heavy `ffmpeg` video transcoding, batch OCR / Whisper / embeddings, or parallel frame/data sweeps (`.starmap()`).
   - **Full Linux VM / Heavy CPU signals -> Agent 37:** `Dockerfile` / `docker-compose.yml` (Docker-in-Docker / Linux amd64 builds on Apple Silicon), `k3s` / Postgres / Redis integration stacks, Android `.apk` / mobile emulator testing (`agent37-android`), XFCE GUI browser debugging (`agent37-ubuntu`), sustained Rust/C++/monorepo compiles (`type: "performance"`), or IP-allowlisted APIs (static outbound IP).

*(Always check the Best-Current-Tool rule first: for quick 2D/video/audio/organic AI-3D assets, `fal.ai` MCP may be faster; for lightweight parametric CAD/3D, `wrong-nebula/forma` may need zero GPU! Use Agent 37 or Modal when real VM/CPU or real NVIDIA GPU compute wins.)*

---

## 2. Routing Matrix: Agent 37 vs Modal

| Workload | Best Host | Exact Configuration | Runner / Pattern |
| --- | --- | --- | --- |
| Quick isolated Linux scripts / untrusted code | **Agent 37** (`default`) | `default` (2–4 vCPU, 4–32 GB RAM) | `.workflow/scripts/agent37-run.py --type default` |
| Docker, Compose, `buildx`, Postgres/Redis, k3s, Linux GUI desktop | **Agent 37** (`vm`) | `template="agent37-ubuntu"`, `type="vm"` (live XFCE on port `6080`) | `.workflow/scripts/agent37-run.py --type vm --template agent37-ubuntu` |
| Android 14 app testing / ADB / live screen | **Agent 37** (`vm`) | `template="agent37-android"`, `type="vm"` (4 vCPU/8 GB+, live noVNC on `6901`) | `.workflow/scripts/agent37-run.py --type vm --template agent37-android --signed-port 6901` |
| Sustained heavy CPU builds (Rust/C++/Playwright suites/fuzzing) | **Agent 37** (`performance`) | `type="performance"` (dedicated held cores, up to 8 vCPU / 64 GB) | `.workflow/scripts/agent37-run.py --type performance --cpu 8 --memory 32` |
| Blender Cycles 3D rendering (single frame or parallel video farm) | **Modal** (GPU) | `gpu="L40S"` (48 GB) + `bpy==4.5.0` + `xorg,libxkbcommon0` (use `@app.function` + `.starmap()` for multi-frame!) | `uv run --with modal .workflow/scripts/modal-run.py --gpu L40S ...` |
| Light GPU tasks / CUDA tests / Whisper / small vision models | **Modal** (GPU) | `gpu="T4"` or `gpu="L4"` (cheapest, per-second billing) | `uv run --with modal .workflow/scripts/modal-run.py --gpu T4 ...` |
| Open-weight LLMs (vLLM/SGLang), Flux/Wan2.1 video, LoRA fine-tuning | **Modal** (GPU) | `gpu="L40S"` / `"A100-80GB"` / `"H100"` / `"B200"` + `modal.Volume` | Custom Modal script (`modal run ...`) + `modal.Volume` for weights |
| Massive parallel batch jobs (100+ OCR/scraping/eval/render workers) | **Modal** (Batch) | `@app.function(max_containers=...)` + `.map()` / `.starmap()` | Custom Modal script (`modal run ...`) |
| Production serverless GPU API backend for a Cloudflare/Vercel app | **Modal** (Endpoint) | `@modal.fastapi_endpoint` / `@modal.asgi_app` (scales to zero!) | Deploy ONLY in Stage 14 after explicit user confirmation (`modal deploy`) |

---

## 3. Standard Execution Flow (Always Follow)

1. **Check Auth First (Zero Cost):**
   - Agent 37: `python3 .workflow/scripts/agent37-run.py --check` (uses `AGENT37_API_KEY`).
   - Modal: `uv run --with modal .workflow/scripts/modal-run.py --check` (uses `~/.modal.toml` or `MODAL_TOKEN_ID` + `MODAL_TOKEN_SECRET`).
   - If auth is missing, explain in 1 plain-English sentence how to configure it and STOP—never fabricate results.
2. **Cost & Confirmation Gate:**
   - **No confirmation needed** for lightweight ephemeral jobs: Agent 37 `default` or small `vm` (2–4 vCPU, deleted right after) and Modal `T4`/`L4` short runs (< 5 min).
   - **Ask user for quick confirmation BEFORE running** when requesting:
     - High-tier GPUs (`A100`, `H100`, `H200`, `B200`, `B300`, or multi-GPU `:n`),
     - Parallel fan-out > 10 containers,
     - Persistent `--keep` Agent 37 VMs or `8 vCPU / 64 GB` instances,
     - Any persistent `modal deploy` (production deploy gate applies!).
3. **Stage-Gate Compliance:**
   - During **Stages 0–5 (`docs_only`)**: You may run remote jobs ONLY to produce research/design assets saved into `docs/research/assets/` or `docs/research/tech/` (e.g., Stage 4b Blender/GPU hero renders). Never write app source files (`src/`).
   - During **Stages 6–13 (`code_locked_to_ticket`)**: Offload builds, Docker/Android tests, or GPU verification freely; keep outputs in the active feature worktree. `modal deploy` is mechanically blocked until Stage 14!
4. **Live Links & Guaranteed Cleanup:**
   - If spinning up an interactive Agent 37 desktop/Android/preview server, immediately mint and share the **clickable signed URL** (`--signed-port 6080` or `6901`).
   - Always use ephemeral cleanup (`try/finally` delete/terminate, built into `agent37-run.py` and `modal-run.py`).
     - **Modal rule:** Always run ephemeral jobs inside `with app.run():` (NOT `modal.App.lookup(..., create_if_missing=True)`!) and call `sb.terminate()` + `sb.wait(raise_on_termination=False)` so the Modal App itself closes cleanly and leaves **0 Live Apps** in the dashboard.
     - **Agent 37 rule:** Delete ephemeral instances immediately; if `--keep` is used, ALWAYS enable `auto_sleep: true` + `auto_delete_seconds`.
   - Record non-trivial compute runs (host, tier, duration, output artifact path) in `AI_USAGE.md`.

---

## 4. Reference Docs (For Live Lookups)

- **Agent 37:** `https://www.agent37.com/docs/llms.txt` | MCP: `agent37-docs` (`https://www.agent37.com/docs/mcp`) | Skill: `npx skills add https://www.agent37.com/docs`
- **Modal:** `https://modal.com/llms.txt` | Skill: `modal skills install --claude --global`
