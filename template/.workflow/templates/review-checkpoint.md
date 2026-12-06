# Review Checkpoint: <TICKET or stage> — <title>

Approved: no
<!-- The human changes this to "Approved: yes" (or tells Claude to). Autopilot writes "Approved: yes (autopilot self-approval, <date>)". /advance refuses until it starts with "yes". -->

## What was built
- 2–4 plain-English bullets: what changed for the user of the app.

## Open it yourself
- Preview: http://localhost:<port>  (started with `<dev command>`; stop with Ctrl+C in its pane)
- Click path: Home → … → … (exact steps to reach the new behaviour)
- PR: <url> · Linear: <url> · Design reference: <OpenDesign/Stitch URL or DESIGN.md section>

## Already verified automatically
- Tests / typecheck / lint / build: <pass counts, command>
- Browser check: acceptance criteria walked through, console + network clean, mobile + desktop
- Review (Stage 9): <critical/important findings fixed>

## Needs a human eye (taste & judgement)
- [ ] Looks right: spacing, alignment, typography and colours match DESIGN.md / the mockup
- [ ] Wording: labels, empty states and error messages read naturally
- [ ] Feel: transitions, loading states and responsiveness feel smooth, nothing jumps
- [ ] Mobile (375px): comfortable to use with a thumb, nothing cut off
- [ ] <story-specific item: e.g. "the chart colours are distinguishable">

## Screenshots
| Desktop (1440px) | Mobile (375px) |
| --- | --- |
| ![desktop](../screenshots/<id>/desktop.png) | ![mobile](../screenshots/<id>/mobile.png) |

## Open assumptions & limitations
- <from docs/ASSUMPTIONS.md, rows for this stage/ticket with status open — or "none">

## Feedback
- <the human's notes; each one becomes a fix now, or a /feature or /bug later>
