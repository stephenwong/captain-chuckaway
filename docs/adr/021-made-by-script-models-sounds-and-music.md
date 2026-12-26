# ADR 021: Models, Sounds and Music Made by Scripts

## Status

Accepted

## Date

2026-12-25

## Context

The placeholder shapes and four simple sounds undersold the game. The approved look needs rounded, detailed toys, and the approved sound plan needs dozens of sounds and some music. Everything must be free to release, and there is no artist or musician.

## Decision

- **Models:** `tools/make_junk.py` builds each kind of junk in Blender and saves it in `game/junk/models/`. Each piece is one mesh, coloured by vertex, sharing one material.
- **The captain:** `tools/make_captain.py` sculpts and draws the portraits of Captain Chuckaway in Blender, one for each mood, and saves them in `game/ui/captain/`.
- **The rest of the crew:** Scripts in `tools/crew/` draw the portraits of Pip and Clause in the same way, for `game/ui/pip/` and `game/ui/clause/`. `tools/crew/slim.py` then turns them into the `.webp` files that the game loads. The moving models are covered by ADR 023 (moving crew characters).
- **The ship:** Scripts in `tools/ship/` draw the hull and the five rooms, for `game/ship/pictures/` (ADR 024, the ship as home).
- **Separate collision shapes:** The simple shapes in each junk file still decide the physics. The detailed model is only for looks and must match them closely.
- **Sounds and music:** Python scripts in `tools/` make every sound and track from scratch. The game plays them through one place, `game/audio/sound.gd`.
- **Fonts:** Lilita One and Fredoka, both under the SIL Open Font Licence, kept beside their licence files.
- **What the game needs to run:** Only the finished files. Blender and the Python packages are needed only to remake them.
- **Full graphics always:** The game never lowers its own graphics. The user asked for this, because their phone is a fast one.

## Rationale

- **No licence problems:** Everything was made for this game or has a licence that allows a free release.
- **Same feel:** Keeping the old collision shapes means the approved physics does not change.
- **Fast enough:** One mesh and one shared material for each piece keeps the number of draw calls low.

## Consequences

- **Changes one line of ADR 008 (repository layout and rules split):** Looks and collision no longer share one shape. The rest of that record still holds.
- **Two things to keep in step:** Changing a collision shape means remaking its model.
- **Cheaper phones are untested:** A slower phone may need a lower setting before any public release.
- **More files:** The app grows by a few megabytes, mostly music.
