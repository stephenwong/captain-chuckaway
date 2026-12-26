# ADR 020: Treasure, Numbered Dumps and Saved Stars

## Status

Proposed

## Date

2026-12-25

## Context

The user wants a polished, replayable game on their phone, with a menu, before the full level plan in ADR 018 (levels and saved progress) is built. They also decided to keep the golden toilet after testing it on the phone. The game needs a list of piles to play, something to aim for in each, and a memory of what was earned.

## Decision

- **Treasure:** Every pile hides a golden toilet. It moves like the core but is pulled sideways twice as hard *(tune)*. A rescue beam at a side wall saves it, and the core's hatch flushes it away. Losing it never costs the win.
- **Playing on:** Once the core is out, the player may keep tapping to save the toilet, or leave with the win.
- **Dumps:** Twelve named piles are listed as plain data in `game/rules/dumps.gd`. Each has a random seed, a number of taps, a target for spare taps, and a beam height and reach. They run from easy to hard, using a mix of these.
- **Surprise pile:** A random pile that can be played for as long as you like. It saves no stars.
- **One at a time:** A dump opens once every dump before it is beaten. One that already has stars stays open. The Surprise Pile is always open.
- **Stars:** One each for getting the core out, having enough taps left, and saving the toilet. They need a win, and each is kept once earned.
- **Saved on the phone:** The stars for each dump, whether the help has been seen, the crew chats already heard (ADR 024, the ship as home), and switches for music, sound, shake, vibration and festive decorations. Nothing else.
- **Bad save file:** A missing or damaged file, or a value of the wrong kind, falls back to the starting value.

## Rationale

- **Seeds before saved piles:** A seed is quick to make and good enough to play. The same seed can settle slightly differently each time, which is why ADR 018 still plans saved piles.
- **Toilet for the third star:** Everyone understands "save the golden toilet". The big group star needs piles that open without a big group, and random piles cannot promise that.
- **One at a time, not all open:** At first every dump could be picked. The crew's chats (ADR 024, the ship as home) then made no sense, because the player could not tell which dump they were about.
- **What is open is worked out from the stars:** Nothing more needs saving, so it can never disagree with them. The game used to save which dump to continue from, and no longer does.

## Consequences

- **ADR 018 still stands as a plan:** If saved piles are built, they replace the seeds. The saved stars are stored by dump number, so reordering the dumps would move them.
- **ADR 017 (how a tap is resolved) needs a follow-up:** Its rule that a level ends as soon as the core is out no longer holds while the toilet is still inside.
- **Not shown to be fair yet:** The dumps were chosen by simulated players, who are better at this than people.
