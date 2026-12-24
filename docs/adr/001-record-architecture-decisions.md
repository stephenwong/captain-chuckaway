# ADR 001: Record Architecture Decisions

## Status

Accepted

## Date

2026-12-24

## Context

Orbital Salvage is starting from a product requirements document, and several technical choices are still open (for example GDScript or C#, and Jolt or Godot's default physics). The reasons behind those choices need to survive after they are made. SchoolBell already has an ADR system that does this, checked by an RSpec spec. This project uses Godot and has no Ruby toolchain.

## Decision

Keep Architecture Decision Records in `docs/adr/`, using SchoolBell's template, numbering, index, and lifecycle rules. Check their integrity with a Python standard-library test in `tests/test_adr.py`.

## Rationale

- **Same format:** One ADR convention across projects is easier to follow.
- **Python over RSpec:** The check needs no dependencies, and no Ruby tooling is added to a Godot project.
- **Python over a GDScript test:** The check runs without a Godot installation.

## Consequences

- **New decisions:** Changes that match the triggers in `docs/adr/README.md` need a new or superseding ADR.
- **Test runtime:** Running the integrity check needs Python 3.
- **No automatic enforcement yet:** The check runs only when invoked, until a CI workflow or hook runs it.
