# ADR 023: Moving Crew Characters

## Status

Proposed

## Date

2026-12-26

## Context

The captain gains a crew: Pip the engineer and Clause the insurance robot. The three of them stand on the ship and should look alive there. Until now the only characters were still portraits, and ADR 021 (models, sounds and music made by scripts) says nothing about anything that moves. There is no artist or animator, and everything must be free to release.

## Decision

- **Made by scripts:** Each character has a script in `tools/crew/`. It sculpts a detailed figure in Blender, makes a light copy, bakes the detail into textures, adds bones and moves, and exports one `.glb` to `game/crew/`, with its textures as `.webp` files beside it to keep the repository small.
- **Limits for each character:** At most 25,000 triangles, one mesh and one material. Pip has a small second material, because the steam from her mug is see-through. The colour and bump textures are at most 2048 pixels, and the shine texture 1024. Clause also has a glow texture of at most 2048, for its screen.
- **Five moves, always with the same names:** `idle-loop`, `look-loop`, `blink`, `habit` and `tapped`.
- **Moves in layers:** `game/crew/crew_member.gd` stacks the moves. Each layer takes over only the bones that its own move changes, so a blink or a look never stops the breathing.
- **Stand-ins:** A character without a usable model is shown by their portrait on a card, or by a simple figure if there is no portrait either.
- **Portraits stay as pictures:** The talking portraits are still drawn by script as in ADR 021. The moving models are used only on the ship.

## Rationale

- **Same way of working as the rest of the art:** Anything can be remade or changed from its script, with no licence to track.
- **Baked detail:** The phone draws a light figure, but it keeps most of the look of the detailed one.
- **Fixed move names:** The game treats every character alike, so adding one needs no new code for their moves.

## Consequences

- **Not proven on a phone yet:** Speed, heat and memory with three characters on screen have to be checked before this can be accepted.
- **Models look plainer than the portraits:** Simple lights on the phone cannot match a finished Blender picture.
- **More to download:** Each character adds several megabytes to the app.
- **Tests guard the limits:** `tests/game/test_crew.gd` checks the triangles, height and moves of every model that exists.
