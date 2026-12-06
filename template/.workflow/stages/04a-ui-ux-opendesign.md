# Stage 4a: OpenDesign System, Live Preview Link & Iterative Review

- **Model / Effort:** `opus` / `high`
- **Safety Lock:** `docs_only` (app code locked; `DESIGN.md`, `docs/research/ux/**`, and OpenDesign MCP are ALLOWED!)
- **Context Target:** < 35%
- **Use:** `OpenDesign MCP`, `frontend-design`, `vercel-labs/agent-skills` (accessibility/Web Design guidelines), `Linear MCP`
- **Keep Out:** **`Google Stitch` (STRICTLY FORBIDDEN until Stage 4b after user reviews & approves OpenDesign!)**, `obra/superpowers`, `src/` code, package installs

## Steps

1. **Update Linear FIRST:**
   - Move `stage_tickets["04a-ui-ux-opendesign"]` to **In Progress** via `Linear MCP`.
2. **Ingest User & Curated Visual References:**
   - Read `specs/<feature>/spec.md`, `specs/<feature>/plan.md`, `docs/research/references/REFERENCES.md`, and inspect any user screenshots/images saved inside `docs/research/references/`.
   - Ask the user 3 concise plain-English questions (explaining terms like *WCAG AA contrast* or *design tokens*):
     1. Confirm which elements from `docs/research/references/` to emulate vs. avoid.
     2. Light mode, dark mode, or both?
     3. Any specific brand colors, layout priorities, or mood adjustments?
3. **Start OpenDesign & Share the LIVE URL IMMEDIATELY:**
   - As soon as you initialize or open a workspace/project in **OpenDesign MCP**, **IMMEDIATELY print the clickable live OpenDesign URL** in chat (and post it as a comment on the Stage 4a Linear ticket!) so the user can watch the live design being built in real time.
   - Write it to `.workflow/preview.json` as `{"label": "OpenDesign", "url": "<url>"}` so the status line keeps showing it.
   - *(If OpenDesign returns a project ID or local preview URL instead of a web link, print the exact URL/command to open it immediately before continuing!)*
4. **Build Complete Design System & Canonical `DESIGN.md`:**
   - Establish visual hierarchy, typography scale, WCAG AA color tokens, spacing/layout grid, responsive breakpoints (mobile 375px -> desktop 1440px), and domain-specific components (citation badges, disclaimers, controls, 3D/map viewport if in spec).
   - **Mandatory 4-State Spec:** Explicitly define **Default, Loading, Empty, and Error** states for every view.
   - Export/write finalized tokens and component rules into `DESIGN.md` at the repo root (and any UX notes in `docs/research/ux/`).
5. **Continuous Iterative Review Loop (DO NOT Rush Into Stitch!):**
   - Present the **live OpenDesign URL** + a clear plain-English walkthrough of `DESIGN.md`.
   - Ask: *"Please inspect the live OpenDesign workspace and tell me everything you'd like changed, tweaked, or added. We will iterate here until you love it—I will NOT touch Stitch until you explicitly approve and run `/advance`."*
   - Apply every round of feedback from the user, re-updating OpenDesign + `DESIGN.md` + Linear checkpoint comments until the user confirms satisfaction.

6. **Review Checkpoint (before the user approves):**
   - Capture screenshots of the key screens (desktop 1440px + mobile 375px where the tool allows) into `docs/screenshots/04a-ui-ux-opendesign/`.
   - Write `docs/reviews/04a-ui-ux-opendesign.md` from `.workflow/templates/review-checkpoint.md`: what was designed, the live link, what you checked (contrast, 4 states, breakpoints), and the human-taste checklist (mood, typography, colour, density, wording). Present it. When the user approves, set `Approved: yes`.

## Exit Gate (HARD STOP — NO STITCH YET!)
- **NEVER launch Stitch in Stage 4a!**
- When the user is completely satisfied:
  - If they want Stitch screen mocks or generated assets (`fal.ai` / `forma`), tell them to run **`/advance`** -> `/clear` -> `/next` for **Stage 4b**.
  - If they want to skip Stage 4b (e.g., OpenDesign alone is sufficient), tell them they can run **`/advance 05-stories-and-linear`**.
  - If in a `/revisit` loop from implementation, tell them to run **`/resume`** (or `/advance` if they also want to update Stitch in Stage 4b).
