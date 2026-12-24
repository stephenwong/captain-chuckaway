# ADR 013: Lower Crush Point During a Chain

## Status

Superseded by ADR-015

## Date

2026-12-24

## Context

This adds to ADR 012 (fill measurement and drop order), which otherwise still stands. Chains are a core feature, but none had happened in play. After a crush, the fullest layer left was often between 40% and 50% full, just short of the crush point.

Options considered: a lower crush point for every crush, a narrower hold, thinner or thicker layers, blockier junk, or a lower crush point only once a chain has started.

## Decision

- **First crush of a turn:** A layer must still be at least 50% full *(tune)*.
- **Follow-up crushes in the same turn:** A layer only needs to be at least 40% full *(tune)*.
- **On screen:** A line on each gauge marks 40%, and layers from 40% to 50% pulse. During a chain, a gauge is full at 40%.

## Rationale

- **It works where the others did not:** In simulated games, no other single change made more than about 15% of crushing turns chain.
- **It rewards planning:** At 40%, a player who planned chains got one in 50% of crushing turns, against 25% for a player who only packed low. Under the old rule these were 9% and 4%.
- **40%, not 45%:** 45% gave 32% and 20%.
- **Nothing else changes:** The hold, the junk and the first crush stay as they were.

## Consequences

- **An easier game:** Only 1 of 48 simulated games ended within 120 drops, against 15 of 48 before. Difficulty must be judged in the Stage 1 playtest. A 3 m wide hold ended 24 of 48.
- **Long chains stay rare:** Most simulated chains were two steps.
- **Simulated only:** These rates come from simulated players and need confirming by hand.
