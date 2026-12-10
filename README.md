<p align="center">
  <img src="docs/assets/hero.svg" alt="Agentic Workflow Kit: a staged, hook-enforced SDLC for Claude Code" width="100%">
</p>

<p align="center">
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-d97757"></a>
  <img alt="Kit version" src="https://img.shields.io/badge/kit-v2.0.0-7aa2f7">
  <a href="https://github.com/prayushkale/agentic-workflow/actions/workflows/test.yml"><img alt="Tests" src="https://github.com/prayushkale/agentic-workflow/actions/workflows/test.yml/badge.svg"></a>
  <img alt="Built for Claude Code" src="https://img.shields.io/badge/built%20for-Claude%20Code-f2b880">
  <img alt="macOS and Linux" src="https://img.shields.io/badge/runs%20on-macOS%20%7C%20Linux-a9b1d6">
</p>

**Turn Claude Code into a disciplined software team.** Install this kit into any project, new or existing. Claude then works in stages: research, spec, architecture, UI/UX design (which you review), stories, parallel implementation, review, and a release that you confirm. Hooks *mechanically* block shortcuts, so Claude can't write app code before the plan exists, commit on `main`, or deploy to production without your say-so.

```bash
curl -fsSL https://raw.githubusercontent.com/prayushkale/agentic-workflow/main/get.sh | bash
```

---

## Contents

- [Why use it](#why-use-it)
- [Quick start (3 steps)](#quick-start-3-steps)
- [How it works](#how-it-works)
- [Prerequisites](#prerequisites)
- [Installation in detail](#installation-in-detail)
- [Commands](#commands)
- [Stage map, models & safety locks](#stage-map-models--safety-locks)
- [All capabilities](#all-capabilities)
- [Notifications & voice](#notifications-sounds--audio-summaries-mac--remote-vm)
- [Remote compute offload](#remote-compute-offload-agent-37--modal)
- [FAQ & troubleshooting](#faq--troubleshooting)
- [Contributing](#contributing) · [License](#license)

---

## Why use it

Coding agents are fast, but left alone they tend to skip straight to code. The kit adds the structure a good team would add, and enforces it with hooks rather than asking nicely.

| Without the kit | With the kit |
| --- | --- |
| The agent starts writing code before the problem is understood | Stages 0–5 are **docs only**: a hook refuses `src/` edits and `npm install` until the spec, architecture and stories exist |
| UI gets improvised in code, then redone | **Stage 4a** designs in OpenDesign and **stops for your review**; Stage 4b refines in Stitch only after you approve |
| "Looks good" quietly means "deploy" | Production deploys are blocked until Stage 14 **and** an explicit confirmation from you; CI deploys need manual approval |
| One long session that fills its context and loses the thread | One stage at a time (`/next` → `/advance`), each loading only its own playbook, so context stays at roughly 30–40% |
| Several agents edit the same files, PRs conflict | Stories carry dependencies and the files they touch, are grouped into **Waves**, built in separate **worktrees**, and merged **one at a time** through a merge lock |
| Nobody knows what the agent assumed | `docs/ASSUMPTIONS.md`, Linear tickets updated at every step, Review Checkpoints with screenshots |
| You watch the terminal all night | `/autopilot` builds ready stories overnight, parks anything that needs a human, and leaves you a morning report |

It works whether you are starting from an empty folder (**greenfield**) or adding to an existing codebase (**brownfield**: Stage 0b maps the code first), on your Mac or on a fresh Linux VM.

---

## Quick start (3 steps)

```bash
# 1. Get the kit (clones to ~/.agentic-workflow; re-run any time to update)
curl -fsSL https://raw.githubusercontent.com/prayushkale/agentic-workflow/main/get.sh | bash

# 2. Install it into a project
~/.agentic-workflow/install.sh ~/code/my-app --new          # empty folder / new idea
~/.agentic-workflow/install.sh ~/code/my-repo --existing    # existing codebase (your CLAUDE.md & settings are kept)

# 3. Start Claude Code there and run the first stage
cd ~/code/my-app && claude
> /next
```

Steps 1 and 2 can also be done in one go: `curl -fsSL …/get.sh | bash -s -- ~/code/my-app --new`.

From then on the loop is simple: **`/next`** does the current stage, you review, **`/advance`** verifies it and unlocks the next one. **`/status`** tells you where you are and what to type next.

<p align="center">
  <img src="docs/assets/statusline.svg" alt="Status line: stage 07, ticket ENG-12, preview on localhost:5174, model opus, context 23%, 5-hour usage 41%, weekly 12%, cost $1.82" width="85%">
  <br><sub>The status line at the bottom of Claude Code shows the stage, ticket, clickable preview, model, context, usage limits and cost.</sub>
</p>

---

## How it works

### 1. A staged pipeline with human gates

Every project moves through the same stages. The ◆ gates wait for **you**.

```mermaid
flowchart LR
    S0["0 · Init<br/>env check, Linear tickets"] --> S1["1a/1b · Research<br/>& Spec"]
    S1 --> S2["2 · Tech research"]
    S2 --> S3["3 · Architecture<br/>plan.md + ADRs"]
    S3 --> S4a["4a · UI/UX<br/>OpenDesign"]
    S4a --> G1{"◆ You review<br/>the design"}
    G1 -- "feedback" --> S4a
    G1 -- "approved" --> S4b["4b · Stitch<br/>& assets"]
    S4b --> S5["5 · Stories<br/>deps + waves"]
    S5 --> S6["6 · Story 0<br/>scaffold + CI/CD"]
    S6 --> LOOP["7–13 · Story Loop<br/>build ∥ verify ∥ review ∥ merge"]
    LOOP --> S14["14 · Release<br/>E2E + security"]
    S14 --> G2{"◆ You confirm<br/>the deploy"}

    classDef docs fill:#1f2440,stroke:#7aa2f7,color:#e6e9f5;
    classDef code fill:#1a2a24,stroke:#7dcfa8,color:#e6e9f5;
    classDef gate fill:#2a1f1a,stroke:#f2b880,color:#f2b880;
    class S0,S1,S2,S3,S4a,S4b,S5 docs;
    class S6,LOOP,S14 code;
    class G1,G2 gate;
```

Blue stages are **docs only**; green stages write code, always on a story branch. Need to go back? `/revisit 04a-ui-ux-opendesign "Add a filter drawer"` rewinds to that stage, and `/resume` returns you to where you were.

### 2. The stage gate: rules enforced by a hook, not by prompts

`.claude/hooks/stage-gate.sh` runs before every file edit and shell command Claude makes:

```mermaid
flowchart TD
    A["Claude wants to<br/>edit a file or run a command"] --> B{"Current safety lock?"}
    B -- "docs_only<br/>(Stages 0–5)" --> C{"App code or<br/>package install?"}
    C -- yes --> X["⛔ Blocked<br/>(finish the plan first)"]
    C -- "no: docs/, .workflow/" --> OK["✅ Allowed"]
    B -- "code_locked_to_ticket<br/>(Stages 6–13)" --> D{"On local main?"}
    D -- yes --> X2["⛔ Blocked<br/>(use the story worktree)"]
    D -- "no: story branch" --> E{"Production deploy?"}
    E -- yes --> X3["⛔ Blocked until Stage 14<br/>+ your confirmation"]
    E -- no --> OK
    B -- "any stage" --> F{"Force-push to main?"}
    F -- yes --> X4["⛔ Always blocked"]

    classDef bad fill:#2a1a1f,stroke:#f7768e,color:#f7768e;
    classDef good fill:#1a2a24,stroke:#7dcfa8,color:#7dcfa8;
    class X,X2,X3,X4 bad;
    class OK good;
```

### 3. The Story Loop: parallel without merge conflicts

Stage 5 records, for each story, what it **depends on** and which files it **touches**. Stories that are independent and don't share files form a **Wave**. `/parallel` opens one **Story Session** per ready story, each with its own git worktree, branch and preview port, in a pane beside yours.

```mermaid
flowchart LR
    BL["backlog.json<br/>deps + touches"] --> W1["Wave 1<br/>Story 0 alone"]
    W1 --> W2["Wave 2"]
    W2 --> A["ENG-2 · login<br/>worktree · :5173"]
    W2 --> B["ENG-3 · dashboard<br/>worktree · :5174"]
    A --> L{{"Merge lock<br/>one at a time"}}
    B --> L
    L --> R["rebase on main →<br/>re-test → CI → squash merge"]
    R --> M[("main")]
    M --> W3["Wave 3<br/>unblocked stories"]
```

Each story goes through RED → GREEN tests (Stage 7), browser verification with desktop and mobile screenshots (Stage 8), security and code review (Stage 9), then PR and merge (Stages 10–13). If a rebase hits a conflict *outside* the story's declared files, the merge stops instead of guessing.

### 4. Overnight autopilot

```mermaid
sequenceDiagram
    autonumber
    participant You
    participant Lane as Autopilot lane
    participant Story as Fresh headless session
    participant GH as GitHub CI
    You->>Lane: autopilot-start.sh --until 07:00
    loop until no ready stories or 07:00
        Lane->>Story: claim next ready story
        Story->>Story: build → verify → self-review
        alt needs a human (token, taste, paid compute)
            Story-->>Lane: park it + log why
        else done
            Story->>GH: PR → CI green → merge
        end
    end
    Lane-->>You: morning report in docs/autopilot/ (+ phone push)
```

Autopilot never deploys, never starts paid compute, and logs every decision it made on its own in `docs/ASSUMPTIONS.md`.

---

## Prerequisites

**Required**

| Tool | Why |
| --- | --- |
| [Claude Code](https://claude.com/claude-code) | Runs the workflow |
| `git`, `bash`, `python3` | Kit scripts (macOS's built-in bash 3.2 is fine) |
| [GitHub CLI `gh`](https://cli.github.com) (logged in) | Repo creation, PRs, CI checks, merges |

**Optional.** Stage 0 checks for these and tells you what is missing. Each comes with a step-by-step guide in `.workflow/guides/`.

| Tool | Used for |
| --- | --- |
| [Linear](https://linear.app) MCP | Tickets created first and updated at every step |
| OpenDesign & [Google Stitch](https://stitch.withgoogle.com) MCPs | Live UI/UX design in Stages 4a / 4b |
| [fal.ai](https://fal.ai) MCP | Generated images, illustrations, video, audio, 3D assets |
| Context7, treg | Up-to-date library docs and web research |
| [herdr](https://herdr.dev/tui/docs/install/) | Story Sessions open as panes beside you |
| Node + Playwright | Browser verification and E2E tests |
| `gitleaks` | Secret scans before commits |
| Modal / Agent 37 | GPU and VM offload for heavy compute |
| Skills: superpowers, mattpocock, trailofbits, vercel, cloudflare … | Extra playbooks the stages call on |

Check your setup any time, without installing anything:

```bash
~/.agentic-workflow/bootstrap-vm.sh --check
```

---

## Installation in detail

### Local Mac

```bash
curl -fsSL https://raw.githubusercontent.com/prayushkale/agentic-workflow/main/get.sh | bash
~/.agentic-workflow/bootstrap-vm.sh --check        # see [OK] / [MISSING]
~/.agentic-workflow/bootstrap-vm.sh --install      # optional: install what's missing
~/.agentic-workflow/install.sh ~/code/my-app --new
```

Prefer not to pipe to bash? Clone instead: `git clone https://github.com/prayushkale/agentic-workflow.git ~/.agentic-workflow`. `get.sh` does nothing more than that, plus updates.

### Fresh Linux VM (only Claude Code installed)

```bash
curl -fsSL https://raw.githubusercontent.com/prayushkale/agentic-workflow/main/get.sh | bash
cp ~/.agentic-workflow/.env.vm.example ~/.env.vm      # optional: FAL_KEY, WORKFLOW_NTFY_TOPIC, …
~/.agentic-workflow/bootstrap-vm.sh --install --env-file ~/.env.vm
~/.agentic-workflow/install.sh ~/code/my-app --new
```

`--with-3d` adds `threejs-skills` + `forma` for 3D projects; `--with-compute` adds the Agent 37 + Modal offload helpers.

<details>
<summary><b>Manual fal.ai MCP setup</b></summary>

- **Local Mac (OAuth browser sign-in):** `claude mcp add --transport http fal-ai https://mcp.fal.ai/mcp-relay`
  (or fal's one-liner: `curl -fsSL https://fal.ai/mcp/install.sh | bash`)
- **Headless Linux VM (API key):**
  ```bash
  export FAL_KEY="your-fal-api-key"
  claude mcp add --transport http fal-ai https://mcp.fal.ai/mcp --header "Authorization: Bearer $FAL_KEY"
  ```
- Verify inside Claude Code with `/mcp`.
</details>

### Existing codebase

```bash
~/.agentic-workflow/install.sh ~/code/my-repo --existing
```

Your `CLAUDE.md` is kept, and the kit's rules go in their own marked block. Your hooks, env and status line in `.claude/settings.json` are merged, not replaced. The workflow adds **Stage 0b**, which maps the codebase (`docs/research/CODEBASE_MAP.md`) before anything else.

### What gets installed

```
your-project/
├── CLAUDE.md                 # kit rules in a WORKFLOW-KIT block; your own rules stay
├── AI_USAGE.md               # usage + cost per stage / story
├── .claude/
│   ├── commands/             # /next /advance /status /parallel /autopilot /feature /bug …
│   ├── hooks/                # stage-gate, notify, session banner, autopilot gate
│   ├── settings.json         # hooks merged with yours
│   └── statusline.sh
├── .workflow/
│   ├── stages/               # one playbook per stage (loaded one at a time)
│   ├── scripts/              # story.sh, ready.sh, parallel.sh, commit-state.sh, wf.py …
│   ├── guides/               # Human Action Cards: tokens, GitHub settings, Linear, herdr …
│   ├── state.json            # current stage + safety lock
│   └── VERSION
└── docs/                     # research, ASSUMPTIONS.md, reviews, screenshots
```

Commit these files so that story worktrees get them (the installer prints the exact command).

### Upgrading

```bash
curl -fsSL https://raw.githubusercontent.com/prayushkale/agentic-workflow/main/get.sh | bash   # update the kit
~/.agentic-workflow/install.sh ~/code/my-app --upgrade                                       # update a project
```

The upgrade replaces kit-owned files (commands, hooks, stages, scripts, guides) and removes kit files that a newer version dropped. It adds new fields to `.workflow/state.json` **without touching your progress** and swaps only the `WORKFLOW-KIT` block of `CLAUDE.md`, so your §8 commands and your own rules stay. Hooks are merged into `.claude/settings.json` without duplicates, and `.workflow/VERSION` is stamped. Backups are saved as `*.pre-upgrade.bak`, and the session banner tells you when a project is behind the kit. To pin a version: `get.sh --ref <tag-or-branch>`.

### Uninstalling

From the project, delete the kit's files and folders: `.claude/commands`, `.claude/hooks`, `.claude/statusline.sh`, `.workflow/`, and the `WORKFLOW-KIT` block of `CLAUDE.md`. Then remove the kit's hook entries and `statusLine` from `.claude/settings.json`. Your code and `docs/` are untouched. To remove the kit itself: `rm -rf ~/.agentic-workflow`.

---

## Commands

| Command | What it does |
| --- | --- |
| **`/next`** | Runs **only** the current stage (or, inside a Story Session, that story's stage). In the main session during the Story Loop it shows the story board. |
| **`/advance`** | Verifies the stage, checks the Review Checkpoint + assumptions gates, commits on the right branch, updates Linear, logs usage/friction, unlocks the next stage. |
| **`/status`** | Progress, story board (waves, running, parked, ports), autopilot state, open assumptions, kit version, exact next command. |
| **`/feature "<idea>"`** | Feature Request mid-build: spec → impact check (UI → `/revisit 04a`) → new Linear stories with dependencies → re-planned waves. |
| **`/parallel [N]`** | Opens a Story Session (worktree + branch + preview port + herdr pane) for every story that can be built now. |
| **`/autopilot on\|off\|status\|report`** | Overnight mode: lanes build, verify, self-review, merge and move on; park what needs a human; morning report. Start lanes with `! .workflow/scripts/autopilot-start.sh --until 07:00`. |
| **`/revisit <stage> "<reason>"`** / **`/resume`** | Rewind to refine an earlier stage (e.g. UI), then return. |
| **`/bug <issue>`** | Linear Bug → `fix/` worktree → root cause → failing test → minimal fix → PR → merge. |
| **`/offload [agent37\|modal\|auto] <task>`** | Heavy CPU/VM/Docker/Android → Agent 37; GPU/Blender/ML/batch → Modal; with cleanup. |
| **`/workflow-retro`** | Self-review of the workflow: what broke, stalled or prompted, and concrete kit fixes. |

Helper scripts (also usable by hand): `.workflow/scripts/story.sh` (`start | stage | park | merge | cleanup | list`), `ready.sh`, `parallel.sh`, `commit-state.sh`, `check-env.sh` (prints only set / not set).

---

## Stage map, models & safety locks

| Stage | Playbook | Model / Effort | Safety lock | Primary output |
| --- | --- | --- | --- | --- |
| **0** | `00-init.md` | `sonnet` / medium | `docs_only` | Env check, **Linear Stages 1–5 tickets created first**, baseline |
| **0b** *(existing only)* | `00b-brownfield-audit.md` | `sonnet` / medium | `docs_only` | `docs/research/CODEBASE_MAP.md` |
| **1a** | `01a-domain-research.md` | `sonnet` / medium | `docs_only` | `SOURCES.md`, `DOMAIN_PRIMER.md`, `references/REFERENCES.md` |
| **1b** | `01b-grill-and-spec.md` | `opus` / high | `docs_only` | `constitution.md`, technology-agnostic `spec.md` |
| **2** | `02-tech-research.md` | `opus` / high | `docs_only` | `TECH_RESEARCH.md` + **Best-Current-Tool Discovery** verdict |
| **3** | `03-architecture.md` | `opus` / high | `docs_only` | `plan.md`, `docs/adr/001-*.md` |
| **4a** | `04a-ui-ux-opendesign.md` | `opus` / high | `docs_only` | **Live OpenDesign URL** + `DESIGN.md` (iterative review; no Stitch yet) |
| **4b** | `04b-ui-ux-stitch-and-assets.md` | `opus` / high | `docs_only` | **Live Stitch URL** + `fal.ai`/`forma` assets |
| **5** | `05-stories-and-linear.md` | `sonnet` / medium | `docs_only` | `tasks.md`, `.workflow/backlog.json` (deps, touches, **waves**) + Linear stories with blocked-by |
| **6** | `06-story-0-foundation.md` | `sonnet` / medium | `code_locked_to_ticket` | Story 0 (own worktree): scaffold, **manual-approval CI/CD**, `main` ruleset + auto-merge |
| **7** | `07-implement-story.md` | `sonnet` / medium | `code_locked_to_ticket` | **Parallel Story Sessions** (worktree + preview port): RED → GREEN |
| **8** | `08-verify-and-browser.md` | `sonnet` / medium | `code_locked_to_ticket` | Tests + browser audit + screenshots + **Review Checkpoint** |
| **9** | `09-review-and-security.md` | `opus` / high | `code_locked_to_ticket` | `/speckit-converge`, `pr-review-toolkit`, `trailofbits` |
| **10–13** | `10-commit-pr-merge.md` | `haiku` / low | `code_locked_to_ticket` | Commits → PR → review → **merge lock** → squash merge → Linear Done |
| **14** | `14-release.md` | `sonnet` / high | `release` | Playwright E2E, security audit, **manual-confirm deploy** |

Models per stage live in `.workflow/models.json`. Change them there.

---

## All capabilities

<details>
<summary><b>Expand the full list</b></summary>

1. **Mechanical stage gate** (`.claude/hooks/stage-gate.sh`): blocks app code (`src/`, `package.json`, `npm install` …) in Stages 0–5, coding on `main` in Stages 6–13, and production deploys until Stage 14 + explicit confirmation.
2. **UI/UX in two steps: 4a (OpenDesign) → your review → 4b (Stitch & assets).** Live, clickable design URLs are posted immediately, and the workflow hard-stops after OpenDesign so you can iterate before Stitch runs.
3. **Generative assets & Best-Current-Tool discovery:** wired for the `fal.ai` MCP (images, illustrations, textures, video, audio, AI 3D). Before adopting a specialized tool, Claude compares 2–3 current agent-native options (e.g. [`forma`](https://github.com/wrong-nebula/forma) vs fal.ai 3D vs Blender) and asks you.
4. **Visual & product references** (`docs/research/references/`): drop in screenshots, mockups or videos of apps you like; Claude adds similar references and feeds them into 4a/4b.
5. **Developer-style rewind:** `/revisit` an earlier stage, then `/resume`.
6. **Linear-first:** all early work items are created before research starts and kept updated at every checkpoint, PR, revisit and completion.
7. **Manual-approval CI/CD:** lint/typecheck/tests on every push/PR; Cloudflare & Vercel production deploys require manual `workflow_dispatch` + GitHub Environment approval.
8. **Fresh-VM bootstrap** (`bootstrap-vm.sh`): audits and installs every CLI, MCP server and Agent Skill.
9. **Remote compute offload:** heavy work is detected and sent to **Modal** (GPU, Blender Cycles, ML, video, batch) or **Agent 37** (Docker/Compose, full Linux VM, Android 14 emulator, heavy builds), with file transfer, live signed URLs and guaranteed cleanup.
10. **Parallel Story Sessions** (`/parallel`): waves, worktrees, preview ports, herdr panes, merge lock.
11. **Overnight autopilot** (`/autopilot`): fresh headless session per story, parks what needs a human, morning report.
12. **Always-visible status line:** stage, ticket, preview, model, context, usage, cost; usage per stage is logged in `AI_USAGE.md`.
13. **Review Checkpoints & screenshots** after 4a, 4b and every UI story (desktop + mobile).
14. **Beginner-proof Human Action Cards** (`.workflow/guides/`): What / Why / exact clicks / check / what to send back, for every manual step.
15. **Living logs:** `docs/ASSUMPTIONS.md` and `.workflow/friction.log` → `/workflow-retro`.
16. **Safe git by construction:** a private GitHub repo from Stage 0, and nothing is ever committed on local `main` after Story 0.
</details>

---

## Notifications, sounds & audio summaries (Mac + remote VM)

- **Local Mac:** a loud chime (`Sosumi`, twice) the moment Claude needs permission or input, then a soft chime (`Glass`) when it finishes, followed by a short spoken summary. Story Sessions say their ticket ("ENG-12 needs your permission…"). Banners need Script Editor notification permission: `.workflow/guides/macos-notifications.md`.
- **Tune:** `WORKFLOW_AUDIO=0` (silence), `WORKFLOW_SPEECH=0` (chimes only), `WORKFLOW_SOUND_ATTENTION`, `WORKFLOW_SOUND_DONE` (any name in `/System/Library/Sounds`), `WORKFLOW_SOUND_VOLUME` (default 2), `WORKFLOW_AUDIO_VOICE`, `WORKFLOW_AUDIO_RATE`.
- **Natural voice (optional, once per Mac):** `.workflow/scripts/tts-setup.sh` installs [Kitten TTS](https://github.com/KittenML/KittenTTS), a small open-source model that runs offline on the CPU (about 370 MB, no torch). `tts-setup.sh --voices` plays all 8 voices; pick one with `WORKFLOW_TTS_VOICE` (default `Jasper`), or go back with `WORKFLOW_TTS=say` / `tts-setup.sh --remove`. If it is missing or fails, the hook falls back to macOS `say`.
- **Autopilot:** silent; phone push via `WORKFLOW_NTFY_TOPIC` only when a story is parked or the night is over.
- **Remote Linux VM (over SSH):** `WORKFLOW_NTFY_TOPIC` ([ntfy.sh](https://ntfy.sh)) and/or `WORKFLOW_WEBHOOK_URL` (Discord/Slack) in `~/.env.vm`.

---

## Remote compute offload (Agent 37 + Modal)

- **Agent 37** (CPU / full Linux VM / Docker / Android 14):
  ```bash
  export AGENT37_API_KEY="sk_live_..."   # from https://www.agent37.com/dashboard/cloud/api-keys
  python3 ~/.agentic-workflow/template/.workflow/scripts/agent37-run.py --smoke-test
  ```
- **Modal** (serverless NVIDIA GPUs / Blender Cycles / parallel batch):
  ```bash
  uvx modal setup                         # browser auth (or MODAL_TOKEN_ID & MODAL_TOKEN_SECRET on VMs)
  uv run --with modal ~/.agentic-workflow/template/.workflow/scripts/modal-run.py --smoke-test --gpu T4
  ```
- Both smoke tests do the full round trip: create the instance or sandbox, upload input, run the compute (+ a GPU check on Modal), download and verify the result, then delete it so billing stops immediately.

---

## FAQ & troubleshooting

<details>
<summary><b>Claude says a hook blocked it. Is something broken?</b></summary>

Probably not, since blocking is the hook's job. Run `/status` to see the current stage and lock. If it's in Stages 0–5, the plan isn't finished yet, so run `/next`. In Stages 6–13, work happens in the story's worktree: `.workflow/scripts/story.sh start <TICKET>`. If you believe the block is wrong, log it with `python3 .workflow/scripts/wf.py friction "<what happened>"` and open an issue.
</details>

<details>
<summary><b>Do I need Linear, Stitch, OpenDesign, fal.ai …?</b></summary>

No, only Claude Code, git, gh and python3 are required. The optional tools make the stages richer. Stage 0 checks your environment and tells you in plain English what's missing and how to add it, and `bootstrap-vm.sh --check` shows the same list at any time.
</details>

<details>
<summary><b>Can I use it on a project that already has a CLAUDE.md and hooks?</b></summary>

Yes, with `--existing`. Your content is kept: the kit's rules go in their own marked block and its hooks are merged next to yours. Backups are written as `*.pre-upgrade.bak`.
</details>

<details>
<summary><b>I don't hear any sounds on my Mac.</b></summary>

Allow notifications for Script Editor (`.workflow/guides/macos-notifications.md`) and check that `WORKFLOW_AUDIO` isn't set to `0`. Test with `afplay /System/Library/Sounds/Sosumi.aiff`.
</details>

<details>
<summary><b>How much context does it use?</b></summary>

Each stage loads only its own playbook, and heavy scans are delegated to subagents. The aim is to stay under 30–40% of the window, and the status line shows the real number. Suggest `/clear` after `/advance`.
</details>

---

## Contributing

Issues and PRs are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md). The kit tests itself offline:

```bash
tests/run.sh
```

Design notes live in [`docs/plans/`](docs/plans), decisions in [`docs/adr/`](docs/adr), and vocabulary in [`GLOSSARY.md`](GLOSSARY.md).

## License

[MIT](LICENSE) © 2026 Prayush Kale
