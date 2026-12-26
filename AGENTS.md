# Captain Chuckaway

Android 3D physics puzzle built with Godot 4.8: implode matching junk to drop a core through a hatch. The requirements are in `working-docs/captain-chuckaway-product-requirements-document.md`.

## Run and Test

Needs Godot 4.8 on the PATH as `godot`, and Python 3.

- **Step by step:** `docs/runbook/` has every job in full: setting up, testing, taking pictures, phone builds, committing and fixing problems. Update it when a job changes.
- **First run on a fresh clone:** `godot --headless --path . --import`
- **Play it:** `godot --path .` (the mouse acts as a finger)
- **On the owner's computer, use Windows Godot and not the one in WSL:** `tools/windows.sh` copies the game to `C:\code\captain-chuckaway` and runs it there on the graphics card. Never edit that copy.
  - **Play:** `tools/windows.sh`. **Tests:** `tools/windows.sh test`, or name some, such as `test test_ship`.
  - **Phone app:** `tools/windows.sh apk` builds it into `build/`. `apk Ship` makes a separate app called "Chuckaway Ship".
  - **Pictures:** `tools/windows.sh <script.gd>` runs a script that takes them.
  - **What it needs:** Godot 4.8, Java 17, the Android tools and the test signing key, all in `C:\code\tools\godot-4.8`.
- **Game tests:** `godot --headless --path . -s addons/gut/gut_cmdln.gd` runs everything in `tests/game/`.
- **Quick checks:** `tools/check.sh` looks for mistakes in the Python and GDScript files, then checks the documents. It takes about a second, so run it before the game tests (ADR 028, quick checks). It never changes a file, and neither tool may be used to reformat the code.
- **Document checks alone:** `python3 -m unittest discover -s tests`
- **Simulated games:** `tools/simulate.sh` plays 160 practice piles for each kind of simulated player, to check balance.
- **Remaking the looks and sounds:** See `tools/AGENTS.md`. `tools/blender.sh <script.py>` runs the art scripts in Blender on Windows (ADR 029, Blender on Windows). It is only needed to change them, since the finished files are in the project.
- **Old packing game:** It is kept only on the `archive/packing-game` branch.
- **Third-party code:** Do not edit `addons/gut`.

## Where Things Are

- **Rule of thumb:** Everything for one feature sits together, so a scene, its script, shaders and pictures share a folder (ADR 027, folders by feature). Plain rules stay apart from nodes (ADR 008, repository layout and rules split).
- **Shared by several places:** It goes in the closest folder above them.

| Folder | What it holds |
| :--- | :--- |
| `game/` | Only what every screen uses: `settings.gd` (saved choices and stars) and `graphics.gd` (everything that differs between Low, Medium and High, ADR 026, graphics levels) |
| `game/play/` | The pile screen: `game.tscn`, the turns, the pile, the camera, and `effects.gd`, which decides when effects play |
| `game/pieces/` | Things in a pile: junk, core, golden toilet and rescue beam |
| `game/rules/` | Plain logic and words with no nodes: groups, pulls, stars, the dumps, `story.gd` (chats on the ship) and `crew_lines.gd` (short lines around a dump) |
| `game/junk/` | One `.tres` file for each kind of junk. Every one in the folder joins the game |
| `game/ship/` | The home screen and its rooms (ADR 024, the ship as home) |
| `game/title/` | The first screen |
| `game/crew/` | The moving characters (ADR 023, moving crew characters) |
| `game/heroes/` | Models and paints of the core, golden toilet and rescue pod |
| `game/world/` | What stands behind and around the pile: sky, hold and hatch |
| `game/fx/` | Blasts, dust and other effects, and `looks.gd`, which makes the paints, glows and shapes that everything shares |
| `game/ui/` | Shared parts such as buttons, `curtain.gd`, which swaps scenes, `menu_screen.gd`, which the title and the ship are built on, and `safe_area.gd`, which keeps clear of the camera hole. `hud/` is for during a dump, `results/` for after it, `menus/` for panels, `talk/` for speech bubbles, and `icons/` and `theme/` serve them all |
| `game/audio/` | Sound and music, all played through `sound.gd` |
| `docs/` | `runbook/` for how to do each job, `adr/` for why things are the way they are, and `images/` for the README. Godot skips this folder |
| `tests/` | Document checks in Python, with the game's own tests in `tests/game/` |
| `tools/` | Scripts that make the art, sound and music, plus `windows.sh`, `blender.sh`, `check.sh` and `simulate.sh` |

## Writing Code

- **Types:** Give every variable and function a type. An untyped one is an error in this project.
- **Shared code:** Look for something to reuse before writing a helper. Share code once two places need the same thing, and not before.
- **No autoloads:** Shared things are classes with static functions, such as `Settings` and `Sound`.
- **Size:** Take a second look at any script over 200 lines. Split it if it does more than one job, and leave it whole if it does one job well.
- **Moving a file:** Use `git mv` and take its `.uid` or `.import` file along. Then search for the old path in `.gd`, `.tscn`, `.tres` and `.md` files, `project.godot` and `export_presets.cfg`.
  - **Folders named in code:** `curtain.gd` lists folders to load early in `_ALSO`, and does not look inside their subfolders. If a move leaves one out, nothing breaks, but the game stutters.
- **Tests:** Add or change tests along with the code. Each file in `tests/game/` is named after what it tests, and a long one is split by topic, such as `test_game_rescue.gd`. Tests of a screen start with `extends GameTest` (`tests/game/support/game_test.gd`), which uses a spare save file, opens a phone-sized screen, taps it, and puts everything back. `PlayTest` (the pile) and `ShipTest` beside it add to that.

## Backlog (Local-Only)

`working-docs/backlog/` is a local-only ranked backlog folder (gitignored, so it may be absent in fresh clones; treat absence as no backlog).

- **Index:** `working-docs/backlog/README.md` holds the rules and the `BL-NNN` entries (always pair an ID with its title). Detail files sit beside it as `BL-NNN-<kebab-slug>.md`.
- **Statuses:** `idea`, `triaged`, `planned`, `in-progress`, `done`, `dropped`.
- **Gates:** `planned` and `in-progress` require a grilled detail file, a rubber-duck plan APPROVE and explicit user approval. `done` also requires a code rubber-duck APPROVE with user approval.
- **Upkeep:** Check the backlog before proposing new features, append candidates during grilling, and flip an entry's Status in the same change that implements or drops it (the file itself is never committed).
- **Enforcement:** `python3 -m unittest discover -s tests` validates it locally and skips when it is absent.

## ADR Policy (Mandatory)

- **Index and template:** `docs/adr/README.md` (canonical index and rules) and `docs/adr/000-template.md`.
- **When required:** Add a new sequentially numbered ADR (or supersede an existing one) whenever a change matches a trigger in `docs/adr/README.md`.
- **Immutability:** Never silently rewrite an accepted ADR. Supersede it with a new ADR and update the old ADR's `## Status` to `Superseded by ADR-NNN`.
- **Enforcement:** Run `python3 -m unittest discover -s tests`, which fails if numbering, required headings, status/date formats, or index entries drift.
- **Summary requirement:** Whenever architectural files change, state the ADR impact in your final summary (which ADR was added or superseded, or why none was required).
