# Public Release — Design

Status: implemented 2026-12-10 (kit 2.0.0).

## Goal

Make the kit usable by anyone: a public repo, a one-line install, and a README that explains to a newcomer what the kit is, why it helps and how to use it.

## Decisions

| # | Decision | Why |
|---|---|---|
| D1 | **MIT** license | The most common license for developer tooling and the least friction for reuse |
| D2 | `get.sh` clones or updates the kit into `${AGENTIC_WORKFLOW_HOME:-~/.agentic-workflow}` and optionally runs `install.sh` | `install.sh` locates the kit from its own directory, so any clone location works. A fixed default path keeps the docs copy-pasteable and makes upgrades a re-run. `git pull --ff-only` refuses to clobber local edits |
| D3 | `get.sh` follows the repo's default branch unless `--ref` is given | Works for released tags and for detached CI checkouts. No tags are needed to install |
| D4 | Graphics are Mermaid (pipeline, stage gate, Story Loop, autopilot) plus two hand-written SVGs (`docs/assets/hero.svg`, `statusline.svg`) | Mermaid renders natively on GitHub and diffs as text. The SVGs are self-contained dark panels, so they read the same on light and dark themes and need no web fonts |
| D5 | CI (`.github/workflows/test.yml`) runs `tests/run.sh` on macOS and Ubuntu with `fetch-depth: 0` | The self-test upgrades a v1 install taken from git history, which needs the full history |
| D6 | `tests/run.sh` unsets every `WORKFLOW_*` variable first | A developer's own settings (e.g. `WORKFLOW_AUDIO=0`) made the notify tests fail locally |
| D7 | Stage 0 points to the kit through `.workflow/kit-source.json` instead of a hard-coded `~/agentic-workflow` | Clone locations differ between users |

## Pre-publish checks

- `gitleaks git .`: no leaks across the full history.
- `git grep` for personal paths: the only hit (an absolute path in the README) was removed.
- `.env.vm` is gitignored and was never committed.
