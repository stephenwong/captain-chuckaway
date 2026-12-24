# Architecture Decision Records (ADRs)

This directory records the significant architectural, technical, and operational decisions for **Orbital Salvage**.

## Index

| ADR | Title | Status | Date |
| :--- | :--- | :--- | :--- |
| [001-record-architecture-decisions.md](001-record-architecture-decisions.md) | Record Architecture Decisions | Accepted | 2026-12-24 |

Start new records from [000-template.md](000-template.md).

## When an ADR is Required

Create a new ADR (or supersede an existing one) whenever a change:

- Adds, replaces, or removes an engine, language, physics backend, plugin, build step, or external service/SDK.
- Changes the physics contract (tick rate, substeps, interpolation, collision layers).
- Changes the input model, camera state machine, or hazard event bus contract.
- Changes the persisted shape of save data or player progress.
- Introduces a major structural reorganisation (scene composition, autoloads, module split, or repository layout convention).
- Changes Android permissions, signing, secret handling, export or release pipeline, or performance budgets.

## Lifecycle Rules

- Valid statuses: `Proposed`, `Accepted`, `Deprecated`, `Superseded by ADR-NNN`.
- **Never silently rewrite an accepted decision.** If a decision changes, create a new sequentially numbered ADR and update the old ADR's `## Status` line to `Superseded by ADR-NNN`.
- Every ADR must be numbered sequentially (`001`, `002`, ...) with no gaps and indexed in the table above.
- Integrity (numbering, required sections, valid status/date, and index sync) is checked by `tests/test_adr.py`:

```bash
python3 -m unittest discover -s tests
```
