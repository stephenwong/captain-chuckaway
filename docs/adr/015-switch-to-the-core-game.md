# ADR 015: Switch to the Core Game

## Status

Accepted

## Date

2026-12-25

## Context

The packing game was playable but not exciting enough. The user disliked the awkward shapes, the gaps and layer wipes that did not seem to work. A throwaway prototype, where imploding groups of junk drops a core through a hatch, went down better.

Options considered were improving the packing game, keeping both games, or replacing packing with the core game.

## Decision

- **Replace packing:** The game becomes the core game. The packing game is kept only on the `archive/packing-game` branch.
- **Junk data:** Each of the five kinds is a `.tres` file in `game/junk/`, as ADR 008 (repository layout and rules split) requires. Heavy junk carries a flag that keeps it out of practice piles.
- **Collision layers:**

| Layer | Used for | Collides with |
| :--- | :--- | :--- |
| **1: Hold** | Floor, slopes and walls | Junk, cores |
| **2: Junk** | Every piece of junk | All four layers |
| **3: Grate** | The barrier over the hatch | Junk only |
| **4: Core** | The cores | Hold, junk, cores |

- **Replaces when accepted:** ADR 010 (snap pieces to close neighbours), ADR 011 (guided fall), ADR 013 (lower crush point during a chain) and ADR 014 (three nearly full layers set themselves off).

## Rationale

- **Physics suits it:** Packing rewards neatness, so every wobble felt like a punishment. Here the tumbling is the fun part.
- **Skill shows:** In simulation, a player who aims won 81% of games and a random one 23%, over 48 games each.
- **One game, not two:** Two half-finished games would split the work.
- **A separate grate layer:** Only the core passes the hatch, with no special code for each piece.

## Consequences

- **Lost work:** Packing rules, controls and tests are removed from the main line.
- **Not proven yet:** This is accepted only if the rebuilt game passes the phone test for feel (BL-002 step 3, replace the packing game with the core game).
- **Name risk:** The game is now closer to other tap-to-pop collapse games, so the name needs a proper check before release.
