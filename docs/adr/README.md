# Architecture Decision Records (ADRs)

This directory records the significant architectural, technical, and operational decisions for **Captain Chuckaway**.

## Index

| ADR | Title | Status | Date |
| :--- | :--- | :--- | :--- |
| [001-record-architecture-decisions.md](001-record-architecture-decisions.md) | Record Architecture Decisions | Accepted | 2026-12-24 |
| [002-godot-4-8-with-the-mobile-renderer.md](002-godot-4-8-with-the-mobile-renderer.md) | Godot 4.8 with the Mobile Renderer | Accepted | 2026-12-24 |
| [003-built-in-jolt-physics.md](003-built-in-jolt-physics.md) | Built-In Jolt Physics on Godot's Fixed Tick | Accepted | 2026-12-24 |
| [004-gdscript-only.md](004-gdscript-only.md) | GDScript Only | Accepted | 2026-12-24 |
| [005-gut-for-automated-game-tests.md](005-gut-for-automated-game-tests.md) | GUT for Automated Game Tests | Accepted | 2026-12-24 |
| [006-rename-the-game-to-collapse-point.md](006-rename-the-game-to-collapse-point.md) | Rename the Game to Collapse Point | Superseded by ADR-019 | 2026-12-24 |
| [007-android-development-export.md](007-android-development-export.md) | Android Development Export | Accepted | 2026-12-24 |
| [008-repository-layout-and-rules-split.md](008-repository-layout-and-rules-split.md) | Repository Layout and the Split Between Rules and Physics | Accepted | 2026-12-24 |
| [009-touch-controls-and-camera.md](009-touch-controls-and-camera.md) | Touch Controls and Camera | Superseded by ADR-016 | 2026-12-24 |
| [010-snap-pieces-to-close-neighbours.md](010-snap-pieces-to-close-neighbours.md) | Snap Pieces to Close Neighbours | Superseded by ADR-015 | 2026-12-24 |
| [011-guided-fall-to-the-landing-outline.md](011-guided-fall-to-the-landing-outline.md) | Guided Fall to the Landing Outline | Superseded by ADR-015 | 2026-12-24 |
| [012-fill-measurement-and-drop-order.md](012-fill-measurement-and-drop-order.md) | Fill Measurement and the Order a Drop Is Resolved | Superseded by ADR-017 | 2026-12-24 |
| [013-lower-crush-point-during-a-chain.md](013-lower-crush-point-during-a-chain.md) | Lower Crush Point During a Chain | Superseded by ADR-015 | 2026-12-24 |
| [014-three-nearly-full-layers-set-themselves-off.md](014-three-nearly-full-layers-set-themselves-off.md) | Three Nearly Full Layers Set Themselves Off | Superseded by ADR-015 | 2026-12-24 |
| [015-switch-to-the-core-game.md](015-switch-to-the-core-game.md) | Switch to the Core Game | Accepted | 2026-12-25 |
| [016-tap-and-look-around-controls.md](016-tap-and-look-around-controls.md) | Tap and Look-Around Controls | Accepted | 2026-12-25 |
| [017-how-a-tap-is-resolved.md](017-how-a-tap-is-resolved.md) | How a Tap Is Resolved | Accepted | 2026-12-25 |
| [018-levels-and-saved-progress.md](018-levels-and-saved-progress.md) | Levels and Saved Progress | Proposed | 2026-12-25 |
| [019-rename-the-game-to-captain-chuckaway.md](019-rename-the-game-to-captain-chuckaway.md) | Rename the Game to Captain Chuckaway | Accepted | 2026-12-25 |
| [020-treasure-dumps-and-saved-stars.md](020-treasure-dumps-and-saved-stars.md) | Treasure, Numbered Dumps and Saved Stars | Proposed | 2026-12-25 |
| [021-made-by-script-models-sounds-and-music.md](021-made-by-script-models-sounds-and-music.md) | Models, Sounds and Music Made by Scripts | Accepted | 2026-12-25 |
| [022-a-livelier-camera.md](022-a-livelier-camera.md) | A Livelier Camera and a Moment of Slow Time | Accepted | 2026-12-25 |
| [023-moving-crew-characters.md](023-moving-crew-characters.md) | Moving Crew Characters | Accepted | 2026-12-26 |
| [024-the-ship-as-home.md](024-the-ship-as-home.md) | The Ship as Home | Accepted | 2026-12-26 |
| [025-steady-60-frames-a-second.md](025-steady-60-frames-a-second.md) | A Steady 60 Frames a Second on Android | Accepted | 2026-12-26 |
| [026-graphics-levels.md](026-graphics-levels.md) | Graphics Levels | Accepted | 2026-12-26 |
| [027-folders-by-feature.md](027-folders-by-feature.md) | Folders by Feature | Accepted | 2026-12-26 |
| [028-quick-checks-with-ruff-and-a-gdscript-linter.md](028-quick-checks-with-ruff-and-a-gdscript-linter.md) | Quick Checks with Ruff and a GDScript Linter | Accepted | 2026-12-26 |
| [029-blender-on-windows.md](029-blender-on-windows.md) | Blender on Windows | Accepted | 2026-12-26 |

Start new records from [000-template.md](000-template.md).

## When an ADR is Required

Create a new ADR (or supersede an existing one) whenever a change:

- Adds, replaces, or removes an engine, language, physics backend, plugin, build step, or external service/SDK.
- Changes the physics contract (tick rate, substeps, interpolation, collision layers).
- Changes the input model, camera behaviour, or the order in which a drop is resolved (settle, fuse, crush).
- Changes the persisted shape of save data or player progress.
- Introduces a major structural reorganisation (scene composition, autoloads, module split, or repository layout convention).
- Changes Android permissions, signing, secret handling, export or release pipeline, or performance budgets.

## Lifecycle Rules

- Valid statuses: `Proposed`, `Accepted`, `Deprecated`, `Superseded by ADR-NNN`.
- **Never silently rewrite an accepted decision.** If a decision changes, create a new sequentially numbered ADR and update the old ADR's `## Status` line to `Superseded by ADR-NNN`.
- Every ADR must be numbered sequentially (`001`, `002`, ...) with no gaps and indexed in the table above.
- Integrity (numbering, required sections, valid status/date, and index sync) is checked by `tests/test_adr.py`:

```bash
python3 -m unittest discover -s tests
```
