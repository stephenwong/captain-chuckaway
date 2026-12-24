# ADR 018: Levels and Saved Progress

## Status

Proposed

## Date

2026-12-25

## Context

Levels need a fair, repeatable start, and stars should survive closing the app. A pile rebuilt from a random seed may settle differently each time. Even a saved pile shifts when loaded live: in simulation, tappable groups changed in 32 of 72 reloads.

## Decision

- **Level files:** Each level is a file in `game/levels/` with a fixed ID, its settled pile, taps, star targets, hatch position, cores and heavy junk.
- **Saving a pile:** Save it only when every piece and core is asleep.
- **Loading a pile:** Load everything frozen and find the groups in that state. Release the pile at the first implosion.
- **Saved on the phone:** Three yes/no star values under each level's ID, plus the shake and vibration switches. Nothing else.
- **Stars:** They need a win, and each is kept once earned.
- **Bad save file:** A missing or damaged file starts fresh.

## Rationale

- **Frozen, not asleep:** Frozen loading changed no groups in 216 simulated reloads. Setting pieces to sleep on load did not help.
- **Separate stars:** Three values let players collect stars over several tries, which a single count could not record.
- **Fixed IDs:** Levels can be reordered without moving anyone's stars.

## Consequences

- **Test every level:** Each must load with its positions unchanged and its expected groups.
- **Small twitch:** Pieces moved up to 5.6 cm on release in simulation. Check on the phone that the implosion hides it.
- **Prove it first:** Try one saved pile before building the level tool.
