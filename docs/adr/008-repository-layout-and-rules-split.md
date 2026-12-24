# ADR 008: Repository Layout and the Split Between Rules and Physics

## Status

Accepted

## Date

2026-12-24

## Context

The game's rules need fast, dependable tests, but physics never settles the same way twice (ADR 003, built-in Jolt physics). New junk should also be easy to add while object sizes are being tuned.

## Decision

- **`game/`:** Holds the scene and the scripts that use nodes, physics, touch and the camera.
- **`game/rules/`:** Holds plain logic that takes data in and gives results out. It must not use nodes, scenes or physics.
- **`game/junk/`:** Holds one `.tres` data file per junk type. The game loads every file in the folder.
- **`tests/game/`:** Holds the GUT tests. The Python document checks stay in `tests/`.
- **One shape for looks and collision:** Each junk part is a simple mesh, and its collision shape is made from that mesh.
- **Screen controls:** The on-screen display reports button presses as signals and never decides the rules.

## Rationale

- **Rules apart from physics:** Rules can be tested exactly, while physics tests check only for acceptable outcomes.
- **Junk as data:** Adding or resizing a type needs no code change.
- **Shared shapes:** The object the player sees always matches the one that collides.

## Consequences

- **Detailed models later:** Final art will need a separate collision shape, so `JunkPart` will have to change.
- **Folder contents matter:** Any `.tres` file placed in `game/junk/` joins the supply, so it must be a junk type.
