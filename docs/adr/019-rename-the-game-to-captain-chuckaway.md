# ADR 019: Rename the Game to Captain Chuckaway

## Status

Accepted

## Date

2026-12-25

## Context

ADR 006 (rename the game to Collapse Point) chose the current name for the packing game and noted a trademark risk. The game has since changed to tapping groups of matching junk, and its story is now about a captain who threw out the ship's spare cores.

A first check on 2026-12-25 found that RealNetworks holds live US registrations for COLLAPSE!, covering downloadable games (3831852) and online games (3840722). Its games are about clicking groups of three or more matching blocks, which is close to this game.

Options considered were keeping Collapse Point, or choosing a new name such as Clatterbang, Heap Heap Hooray, Captain Clearout or Captain Chuckaway.

## Decision

- **Name:** Call the game Captain Chuckaway, and give the captain in the story the same name.
- **Development app identifier:** Change the placeholder in ADR 007 (Android development export) from `com.example.collapsepoint` to `com.example.captainchuckaway`. The final identifier is still to be chosen before the first store release.
- **Timing:** Rename the project files once BL-002 step 2 (rebuild the game) is finished, and before saved progress is added in step 6.
- **History:** Leave earlier ADRs, archived documents and the `archive/packing-game` branch as they are.
- **Replaces when accepted:** ADR 006 (rename the game to Collapse Point).

## Rationale

- **Lower risk:** The name does not use "collapse". The first check found no exact match in the US trademark register, on the US App Store, on Steam or in a quick Google Play search.
- **Tells the story:** The captain chucked away the cores, and the player gets them back.
- **Early is cheap:** Nothing has been released, and an Android package name cannot change once the game is on Google Play.

## Consequences

- **Still to check:** Registers in Australia, Europe and the UK have not been searched. This was a first look, not legal advice, so check again before release.
- **Separate app on the phone:** A new identifier installs beside the old development build, which must be removed by hand.
- **Long name:** It may be cut short under a phone icon.
- **British and Australian wording:** Some players may not know "chuck away".
- **Repository name:** Renaming the GitHub repository and local folder is a separate step that needs the user's approval.
