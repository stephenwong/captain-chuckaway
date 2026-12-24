# ADR 014: Three Nearly Full Layers Set Themselves Off

## Status

Superseded by ADR-015

## Date

2026-12-24

## Context

This adds to ADR 012 (fill measurement and drop order) and ADR 013 (lower crush point during a chain), which both still stand. In play on the phone, the user filled five layers to between 41% and 47%. Junk on top stopped them from topping up any of those layers to 50%, so nothing crushed and the hold filled up.

Options considered: do nothing, a button that fires the crusher, or firing by itself at two, three or four nearly full layers.

## Decision

- **Trigger:** If no layer is 50% full but at least three are 40% full *(tune)*, crush the fullest one. The lowest wins a tie.
- **What follows:** The turn carries on as a chain, so the other layers can crush at 40% for a higher multiplier.

## Rationale

- **It fixes the dead end:** In simulated games of up to 120 drops, a player who packed loosely lost 17 of 24, and 16 of those ended with three or more nearly full layers. With this rule they lost 8, none of them that way.
- **More chains for that player:** They went from 2.4 to 4.1 chains per 100 drops. The two tidier simulated players hardly changed.
- **Three, not two or four:** Two made the game almost impossible to lose. Four still left 9 of 24 games ending with three or more nearly full layers.
- **No new button:** There is nothing extra to learn or press.
- **Fullest first:** Crushing all of them together would count as a single crush with no chain.

## Consequences

- **An easier game:** The tidier simulated players did not lose within 120 drops. Difficulty must be judged in the Stage 1 playtest.
- **Hidden rule:** Only the pulsing gauges hint at it, so playtesters may need to discover it.
- **Simulated only:** These numbers need confirming by hand.
