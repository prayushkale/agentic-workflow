# Stage 0b: Existing Codebase Audit (Brownfield Projects Only)

- **Model / Effort:** `sonnet` / `medium`
- **Safety Lock:** `docs_only` (read-only on existing app code!)
- **Context Target:** < 35% (use a read-only subagent to scan large repos!)
- **Use:** Read-only codebase inspection (subagent preferred)
- **Keep Out:** Editing any existing source code, package installs, `obra/superpowers`

## Steps

1. **Read-Only Codebase Scan (Subagent Recommended):**
   - Delegate repo scanning to a read-only subagent so raw file listings don't bloat this session's context.
   - Map out:
     - Directory layout & entry points
     - Tech stack, framework versions, package manager, runtime/hosting target
     - Existing data models, API routes, auth, and state management
     - Existing design system / CSS framework / UI components
     - Test runners, linters, typecheckers, and CI/CD pipelines
     - **Remote compute / hardware signals:** Check for `.blend` / `bpy`, `torch` / `cuda` / `diffusers` / `vllm`, heavy `ffmpeg` / OCR / ML batch jobs (**Modal GPU/batch**), or `Dockerfile` / `docker-compose.yml` / `k3s` / Android `.apk` / heavy Rust or C++ builds (**Agent 37 VM/performance**).
     - Known pain points, tech debt, or constraints relevant to `task.txt`
2. **Write `docs/research/CODEBASE_MAP.md`:**
   - Present findings clearly with plain-English explanations of key architectural patterns found in the repo.
   - Note what can be reused vs. what should NOT be disturbed.
   - If heavy CPU/VM or GPU signals were found, record them in `.workflow/state.json -> compute_profile` and note recommended **Agent 37** / **Modal** offload rules (see `.workflow/compute-offload.md`).
3. **Update `docs/research/INDEX.md`:**
   - Register `docs/research/CODEBASE_MAP.md` with today's verified date.
4. **Update `CLAUDE.md` §8 (Project Tech Commands):**
   - Record the existing project's verified dev, lint, typecheck, and test commands (read from `package.json` / config files—do NOT run installs).

## Exit Gate (HARD STOP)
- Do NOT edit any source files or start planning features yet.
- Present a plain-English summary of `docs/research/CODEBASE_MAP.md` and ask the user if anything looks inaccurate.
- Instruct the user to run `/advance` when satisfied, then `/clear` and `/next`.
