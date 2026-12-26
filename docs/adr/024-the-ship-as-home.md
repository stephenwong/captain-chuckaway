# ADR 024: The Ship as Home

## Status

Proposed

## Date

2026-12-26

## Context

The twelve dumps had no reason behind them and nothing changed as they were beaten. The crew's story needs a place where rescued cores visibly matter and where the crew can talk. The player's saved stars, and the way a dump is played, had to stay as they were.

## Decision

- **A new screen between the title and the dumps:** `game/ship/` shows a cutaway ship with five rooms. Play on the title leads to it, and Home leads back to it.
- **A first win goes home:** The big button on the results is "Take it home" the first time a dump is beaten, and the ship then tells the next chat by itself. It stays that way after later wins until the ship has told the newest chat. Players missed the story when they had to look for it. Other wins go straight on to the next pile.
- **One value turns it off:** Setting `Curtain.home` in `game/ui/curtain.gd` to `Curtain.TITLE` brings back the old route, with no ship.
- **Progress is worked out, not saved:** The ship counts the dumps whose first star is earned. Each one is a core brought home, and it switches something on.
- **Each chat belongs to one dump:** It is headed "Back from" and that dump's name, and its last line leads to the next dump, which the big button then names. If several chats are waiting, they follow each other by themselves, unless the player skips one, so the last one heard still matches the button. A chat waits until every dump before it is beaten, so an old save with gaps hears the story in order.
- **One new saved value:** `heard` lists the crew chats already heard, by id. Resetting the stars clears it too.
- **Story rules are plain code:** `game/rules/story.gd` and `game/rules/crew_lines.gd` decide who says what and when, and need no scene (ADR 008, repository layout and rules split).
- **Rooms are pictures seen from a fixed eye:** Scripts in `tools/ship/` draw each room in Blender at three levels of light. The game's camera never moves from the point they were drawn from. It zooms and slides by changing its lens, so the pictures always line up with the moving crew in front of them.
- **Limits for the ship screen:** At most 100 draw calls, 150,000 triangles, and 96 MB of textures for the ship and crew together, compressed for phones with mipmaps.

## Rationale

- **Pictures instead of full rooms:** They look far richer than rooms the phone would have to draw and light itself, and cost very few draw calls.
- **Counting stars instead of saving cores:** The ship can never disagree with the stars, and older saves light it up straight away.
- **An easy way back:** The ship can be dropped after a phone test without unpicking the rest.

## Consequences

- **Changes to saved dumps must keep the first star:** The ship depends on it, so this limits any later work on ADR 018 (levels and saved progress).
- **Dumps cannot be reordered freely:** The chats, like the saved stars, belong to dump numbers.
- **The eye is fixed in two places:** Moving it in `game/ship/ship_view.gd` or in the drawing scripts means drawing every room again.
- **One more screen before a dump:** Getting from the title to a dump takes one more tap.
- **Not proven on a phone yet:** Loading time, memory and speed have to be checked before this can be accepted.
