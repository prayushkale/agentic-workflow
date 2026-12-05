# Stage 1a: Domain Grounding, Primary Sources & Visual References

- **Model / Effort:** `sonnet` / `medium`
- **Safety Lock:** `docs_only`
- **Context Target:** < 35%
- **Use:** `treg.to` (primary for external web/gov/municipal sources, especially on VMs), `Linear MCP`
- **Keep Out:** `BMAD-METHOD`, `Context7`, `cloudflare/skills`, `OpenDesign`, `Stitch`, `threejs-skills`, `obra/superpowers`, tech-stack proposals

## Steps

1. **Update Linear FIRST:**
   - Move `stage_tickets["01a-domain-research"]` to **In Progress** and add a "Started" comment via `Linear MCP`.
2. **Collect User Visual & Product References:**
   - Check `docs/research/references/` for any screenshots, mockups, PDFs, or videos the user already added.
   - Ask the user explicitly:
     > *"Do you have any screenshots, mockups, videos, or links to similar apps showing the look/feel or UX you want? Drop files into `docs/research/references/` (or paste links here) so I can analyze them and feed them into UI/UX design later!"*
3. **Archive Primary Domain Sources Locally (VM-Safe via `treg.to`):**
   - Read `task.txt` (and `docs/research/CODEBASE_MAP.md` if existing project). Do **NOT** propose frameworks or code yet.
   - Use **`treg.to`** first to locate authoritative primary sources (e.g., municipal zoning ordinances, regulations, industry standards) so VM IPs are never blocked.
   - Save each primary source in `docs/research/domain/sources/<slug>.md` with YAML frontmatter:
     `source_url`, `authority`, `document_name`, `effective_date`, `retrieved_date`, `sections_covered`.
4. **Curate Similar-Product Visual & UX References:**
   - Using `treg.to` / web search, locate 3–5 real-world similar apps, dashboards, or visual/video references (capturing key URLs, layout notes, and screenshots if fetchable) and combine them with the user's files from `docs/research/references/`.
   - Write `docs/research/references/REFERENCES.md` cataloging every user-provided image/file and curated product reference, noting *what* to borrow (layout, typography, controls, visual polish) and *what to avoid*.
5. **Write Provenance, Plain-English Primer & Update Index:**
   - Write `docs/research/domain/SOURCES.md` (clickable URL provenance table) and `docs/research/domain/DOMAIN_PRIMER.md` (plain-English synthesis + glossary).
   - Update `docs/research/INDEX.md` and post a progress checkpoint comment on the Stage 1a Linear ticket.

## Exit Gate (HARD STOP)
- Ask the user to **spot-check 2–3 URLs** in `SOURCES.md` and review `REFERENCES.md` (adding any more screenshots if they wish).
- Iterate on any feedback. Do NOT start grilling or writing `spec.md` in this session.
- When satisfied, instruct the user to run `/advance`, `/clear`, switch to `/model opus`, and run `/next` for Stage 1b.
