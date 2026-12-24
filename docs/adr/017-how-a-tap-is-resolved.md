# ADR 017: How a Tap Is Resolved

## Status

Accepted

## Date

2026-12-25

## Context

A tap sets off an implosion, a tumbling pile and perhaps a chain. These steps must never overlap or get stuck, and the player must always end up with a tap to make, a win or a loss.

## Decision

- **Groups:** Physics reports which pieces touch, using shapes 8% larger than the real ones. Plain rules then find sets of three or more of the same kind.
- **Order after a tap:**
  1. Take one tap and light up the group while it swells.
  2. Remove the group and pull nearby junk and cores towards its middle. A core feels only a quarter of any upward pull *(tune)*.
  3. Wait until everything is nearly still, or 2.5 seconds *(tune)*.
  4. Set off any new match of four or more *(tune)* and go back to step 2 with a longer chain. Groups that were already waiting do not go off.
  5. Otherwise, check for a loss or give the player the next tap.
- **Winning:** The level is won as soon as the last core is out, whatever step is running.
- **Last tap:** A core still falling gets up to 5 more seconds *(tune)* before a loss.
- **Free shake:** With nothing to tap, the pile shakes, at most three times in a row. The last may convert pieces near a core into a match. If that fails, the level is lost.
- **Free rescue:** If a core below 1.6 m *(tune)* spends two turns in a row *(tune)* with no group that clears junk over the hatch and pulls it that way, three touching pieces there become a match. Nothing goes off by itself after a rescue. Changed pieces also change shape and may stop touching, so a rescue that makes no useful match is tried again at once, with at most three rescues in total per tap. Once there is a useful match, a large message appears and its pieces flash, then glow through the pile until the next tap.
- **Explaining chains:** Every chain step shows its number and the reason under it, such as "4 crates came together!".
- **Heavy junk:** It never groups, chains or gets converted.
- **Replaces when accepted:** ADR 012 (fill measurement and drop order).

## Rationale

- **Waiting groups stay put:** Otherwise one tap could clear groups the player was saving.
- **Less upward pull:** The core should not be dragged back up by a match above it.
- **Four to chain, not three:** The user found four hard to plan for. In 120 simulated games per player, chaining on three let random tapping win 99% of games, and still 70% with only five taps.
- **Rescue only after two turns:** Rescuing at once raised the aiming player from 86% to 96% wins over 240 simulated games. Waiting two turns gave 92%, and moved the random player only from 34% to 37%.
- **Rules apart from physics:** Finding groups from a list of touching pairs can be tested exactly.

## Consequences

- **Always ends:** Limits on settling, shakes and the last tap mean a level cannot get stuck. Tests must cover each one.
- **Not identical everywhere:** The same tap can play out slightly differently on another phone.
