# ADR 016: Tap and Look-Around Controls

## Status

Accepted

## Date

2026-12-25

## Context

The core game has no piece to hold, turn or drop. The player needs to choose a group and see around a full pile with one hand. Options were a tap with a free-turning view, or a tap with the packing game's four fixed views.

## Decision

- **Tap:** Touching a bright group lights it up, and lifting the finger implodes it.
- **Pull arrow:** While a group is pressed, an arrow on the core shows which way it will first be pulled, and how hard. There is no arrow if the group is too far away to pull it.
- **Look:** Dragging turns the view all the way round and tilts it from nearly level to nearly overhead.
- **Telling them apart:** Once a finger has moved 30 pixels *(tune)*, it is a drag and can no longer implode anything.
- **One finger:** Other fingers are ignored while one is down.
- **Dull pieces:** Tapping one shows how many more matching pieces it needs.
- **Back gesture:** Android's back gesture still does not close the game.
- **Replaces when accepted:** ADR 009 (touch controls and camera).

## Rationale

- **Free view:** Matches can be hidden inside the pile, so four fixed views would not be enough.
- **An arrow, not a full preview:** The pile tumbles too much to show exactly where the core will end up.
- **Implode on lifting:** The player can see what will go, and can drag away to cancel.
- **Already tried:** The user played the prototype with these controls on a Samsung Galaxy S25.

## Consequences

- **Hidden matches:** If new players still miss them, try fading the pieces in front.
- **Different screens:** The 30-pixel limit may feel different on other phones, so check it when one is available.
