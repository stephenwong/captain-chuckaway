# Orbital Salvage

Android physics-stacking game built with Godot 4.3+. The requirements are in `working-docs/orbital-salvage-product-requirements-document.md`.

## Backlog (Local-Only)

`working-docs/backlog/` is a local-only ranked backlog folder (gitignored, so it may be absent in fresh clones; treat absence as no backlog).

- **Index:** `working-docs/backlog/README.md` holds the rules and the `BL-NNN` entries (always pair an ID with its title). Detail files sit beside it as `BL-NNN-<kebab-slug>.md`.
- **Statuses:** `idea`, `triaged`, `planned`, `in-progress`, `done`, `dropped`.
- **Gates:** `planned` and `in-progress` require a grilled detail file, a rubber-duck plan APPROVE and explicit user approval. `done` also requires a code rubber-duck APPROVE with user approval.
- **Upkeep:** Check the backlog before proposing new features, append candidates during grilling, and flip an entry's Status in the same change that implements or drops it (the file itself is never committed).
- **Enforcement:** `python3 -m unittest discover -s tests` validates it locally and skips when it is absent.

## ADR Policy (Mandatory)

- **Index and template:** `docs/adr/README.md` (canonical index and rules) and `docs/adr/000-template.md`.
- **When required:** Add a new sequentially numbered ADR (or supersede an existing one) whenever a change matches a trigger in `docs/adr/README.md`.
- **Immutability:** Never silently rewrite an accepted ADR. Supersede it with a new ADR and update the old ADR's `## Status` to `Superseded by ADR-NNN`.
- **Enforcement:** Run `python3 -m unittest discover -s tests`, which fails if numbering, required headings, status/date formats, or index entries drift.
- **Summary requirement:** Whenever architectural files change, state the ADR impact in your final summary (which ADR was added or superseded, or why none was required).
