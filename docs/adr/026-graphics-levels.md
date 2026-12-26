# ADR 026: Graphics Levels

## Status

Accepted

## Date

2026-12-26

## Context

The game always draws its full look, which suits the user's fast phone. ADR 021 (models, sounds and music made by scripts) warned that a slower phone may need a lower setting before any public release. The user wants the graphics finished in one go, so that setting is added now.

## Decision

- **Three levels in the settings:** Low, Medium and High. High is the full look and the one the game starts with.
- **Only the player changes it:** The game never lowers a level by itself. This keeps the "full graphics always" rule of ADR 021.
- **One table:** `game/graphics.gd` holds every value that differs between the levels.

| Part | Low | Medium | High |
| :--- | :--- | :--- | :--- |
| Size of the 3D picture | 70% | 85% | 100% |
| Smoothing of edges (MSAA) | None | 2x | 4x |
| Shadow picture | 1024, hard edges | 2048, soft edges | 4096, soft edges |
| Glow | No | Yes | Yes |
| Ripples and black holes that bend the picture | No | No | Yes |
| Bits thrown out by each blast | 50% | 75% | 100% |

- **Every 3D picture follows it:** The level applies to the whole screen and to the small 3D views in the menus. Every screen has a backdrop, and the backdrop applies the level as the screen opens.
- **At once:** A new choice shows straight away, without a restart.
- **One new saved value:** `graphics` is 0, 1 or 2. Anything missing or unreadable counts as High. Resetting the stars leaves it alone.
- **Looks only:** A level never touches the physics, the rules or the length of an effect.

## Rationale

- **These parts cost the most:** They decide how many dots are drawn, how often, and how much memory the pictures need. None of them needs a second set of models or textures, so the app does not grow.
- **Sharp words:** Only the 3D picture shrinks. Words and buttons are drawn on top at full size.
- **No automatic choice:** A guess by the game could spoil the look on a phone that can manage it.

## Consequences

- **Adds to the saved values listed in ADR 020 (treasure, numbered dumps and saved stars):** The rest of that record still holds.
- **New 3D views need nothing extra:** A view made while a screen opens is found by itself. One made later has to call `Graphics.apply`.
- **Every place with its own air is expected to glow:** A new `WorldEnvironment` without glow would gain it on Medium and High.
- **A short stop when changing level:** New shadow settings make the engine prepare its paints again.
- **Tests guard the piles:** The same pile has to fall and collapse in exactly the same way on all three levels.
- **Not measured on a phone yet:** The gain in speed, heat and memory has to be checked on a real and preferably slower phone before this can be accepted.
