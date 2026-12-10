# Contributing

Thanks for helping improve the kit. It is small on purpose: Bash, a little Python, and Markdown playbooks that Claude Code reads.

## Layout

| Path | What it is |
| --- | --- |
| `template/` | Everything copied into a project: `.claude/` (commands, hooks, status line), `.workflow/` (stages, scripts, guides), `CLAUDE.md` |
| `install.sh`, `lib/install_helpers.py` | Install and upgrade logic (merges settings, swaps the `WORKFLOW-KIT` block of `CLAUDE.md`, stamps `VERSION`) |
| `get.sh` | One-line installer (clones or updates the kit into `~/.agentic-workflow`) |
| `bootstrap-vm.sh`, `workflow-deps.json` | Audit and install the CLIs, MCP servers and skills the workflow uses |
| `tests/run.sh` | Self-test: runs offline in a temp dir with a fake `gh` |
| `docs/adr/`, `docs/plans/`, `GLOSSARY.md` | Decisions, designs and vocabulary |

## Making a change

1. Branch from `main`.
2. Change the kit. Keep scripts compatible with macOS `/bin/bash` 3.2: no associative arrays, and guard empty arrays under `set -u`.
3. Add or adjust a case in `tests/run.sh`, then run it: `tests/run.sh` (it must end with `0 failed`).
4. If the change affects installed projects, bump `VERSION` (semver) so `install.sh --upgrade` and the session banner pick it up.
5. Open a PR describing what changed for someone using the kit. CI runs the self-test on macOS and Ubuntu.

## Ideas from real use

Inside a project, `/workflow-retro` turns `.workflow/friction.log` into concrete kit improvements. Those proposals are the best source of issues and PRs here.

## Security

Never commit keys or tokens. If you find a security problem in the hooks (for example a way around the stage gate or the deploy gate), open a private security advisory on GitHub instead of a public issue.
