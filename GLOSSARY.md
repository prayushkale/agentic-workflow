# Glossary

Language of the Smart Staggered Agentic Workflow Kit.

**Stage**: One step of the workflow (e.g. 04a, 07) with its own playbook, safety lock and exit gate. Only one Stage is current per project.
_Avoid_: step, phase (a Phase groups several Stages)

**Story**: One unit of product work created in Stage 5, tracked as a Linear issue, built on its own branch and merged by its own PR.
_Avoid_: task, ticket (the Linear issue is the Story's ticket, not the Story itself)

**Feature Request**: New or changed product behaviour raised after Stage 5, which is turned into new Stories without interrupting the Story in progress.
_Avoid_: new requirement, change request

**Bug**: Existing behaviour that does not match the spec; fixed through the bug loop, never through a Feature Request.

**Wave**: A set of Stories whose dependencies are all merged and which touch no shared hotspot, so they can be built in parallel.

**Story Session**: A separate Claude Code session, in its own worktree and pane, that carries one Story from implementation to PR.

**Autopilot**: A mode where the workflow keeps completing Stories without waiting for the human, taking its own recommended action at every decision.

**Revisit**: Going back to refine an earlier Stage's output, then returning to where you were.

**Review Checkpoint**: A hard stop after a Stage or Story with something visible, where the human checks what was built and approves it before the workflow moves on.

**Human Action Card**: An instruction for something only the human can do, written for someone who knows nothing about it: what, why, click-by-click steps, how to verify, what to send back.

**Assumption**: Something taken as true without confirmation, recorded with its Stage and status (open, confirmed or wrong).

**Limitation**: A known gap or constraint in what was built or how, recorded alongside Assumptions.

**Friction**: Anything in the workflow itself that broke, stalled or prompted needlessly; collected to improve the kit, not the product.
