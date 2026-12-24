# ADR 011: Guided Fall to the Landing Outline

## Status

Superseded by ADR-015

## Date

2026-12-24

## Context

This adds to ADR 003 (built-in Jolt physics) and ADR 010 (snap pieces to close neighbours), which both still stand. On the phone, snapped pieces clipped their neighbours on the way down and missed the landing outline. In a simulation, 70% of random drops touched something early.

Options considered: a wider gap beside neighbours, or moving the piece by code until it lands.

## Decision

After Drop, move the piece straight down by code to the spot the outline shows, speeding up like a real fall. Add its physics body there, moving down at 2 m/s *(tune)*. Ignore moves and turns during the fall.

## Rationale

- **The outline stays honest:** The fall uses the same check as the outline, so nothing can catch the piece on the way.
- **Measured result:** Over 480 simulated drops, pieces touched down about half a centimetre from the outline. The typical final miss fell from 11 cm to 4 cm, or from 5 cm to 1 cm for pieces that stayed upright. In an early trial, a wider gap stopped the clipping but did not improve where pieces ended up.
- **Still physical:** Once down, a piece can tip, slide and push others.

## Consequences

- **Unstable spots still tip:** In the same simulation, 36% of drops still ended more than 15 cm away, against 41% before. Most of these tipped over after landing on something uneven.
- **Softer impacts:** Pieces hit the pile at 2 m/s, so landing feedback must use the speed of the guided fall.
- **Moving junk:** Falling pieces do not push anything until they touch down.
