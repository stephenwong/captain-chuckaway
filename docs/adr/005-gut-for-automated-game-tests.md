# ADR 005: GUT for Automated Game Tests

## Status

Accepted

## Date

2026-12-24

## Context

The game rules and physics need tests that run from the command line. ADR 002 (Godot 4.8 with the Mobile renderer) noted that GUT listed support only up to Godot 4.7. The alternative, gdUnit4, listed only a 4.8 development build.

GUT 9.7.1 was tried on Godot 4.8 stable without a display. It reported a passing test, reported a deliberate failure with a failing exit code, and ran a Jolt physics test.

## Decision

Use GUT 9.7.1, kept in the repository at `addons/gut`. Put game tests in `tests/game/` and run them with:

```bash
godot --headless --path . -s addons/gut/gut_cmdln.gd
```

## Rationale

- **It works on 4.8:** This was checked directly, so the fallback to Godot 4.7.2 is not needed.
- **Fits GDScript:** Tests use the same language as the game (ADR 004, GDScript only).
- **Kept in the repository:** Everyone runs the same version, and a fresh clone needs no plugin download.

## Consequences

- **Not officially listed:** GUT may still have undiscovered problems on 4.8. Move to its 4.8 release when there is one.
- **First run:** A fresh clone needs `godot --headless --path . --import` once before the tests.
- **App size:** GUT and the tests must be left out of Android builds when the export settings are created.
- **Limits:** These tests cannot judge how the game feels, or how fast it runs on a phone.
