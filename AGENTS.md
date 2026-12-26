# Captain Chuckaway

Android 3D physics puzzle built with Godot 4.8: implode matching junk to drop a core through a hatch. The requirements are in `working-docs/captain-chuckaway-product-requirements-document.md`.

## Run and Test

Needs Godot 4.8 on the PATH as `godot`, and Python 3.

- **First run on a fresh clone:** `godot --headless --path . --import`
- **Play it:** `godot --path .` (the mouse acts as a finger)
- **On the owner's computer, use Windows Godot and not the one in WSL:** `tools/windows.sh` copies the game to `C:\code\captain-chuckaway` and runs it there on the graphics card. Never edit that copy.
  - **Play:** `tools/windows.sh`. **Tests:** `tools/windows.sh test`, or name some, such as `test test_ship`.
  - **Phone app:** `tools/windows.sh apk` builds it into `build/`. `apk Ship` makes a separate app called "Chuckaway Ship".
  - **Pictures:** `tools/windows.sh <script.gd>` runs a script that takes them.
  - **What it needs:** Godot 4.8, Java 17, the Android tools and the test signing key, all in `C:\code\tools\godot-4.8`.
- **Game tests:** `godot --headless --path . -s addons/gut/gut_cmdln.gd` runs everything in `tests/game/`.
- **Document checks:** `python3 -m unittest discover -s tests`
- **Simulated games:** `tools/simulate.sh` plays 160 practice piles for each kind of simulated player, to check balance.
- **Remaking the looks and sounds:** Only needed to change them, since the finished files are in the project (ADR 021, models, sounds and music made by scripts).
  - **Sound effects:** `uv run tools/sound/make_sfx.py`, then check them with `tools/sound/measure.py`.
  - **Music:** `tools/make_music.py`. **Junk models:** `tools/make_junk.py`, which needs a Python with Blender (`bpy`).
  - **Captain portraits:** `tools/make_captain.py`, which needs Blender's Python too.
  - **Pip, Clause and the moving crew:** the `make_` scripts in `tools/crew/`. `make_captain_model.py` makes the captain's moving model, and `crew_kit.py` and `crew_bake.py` hold the shared tools. After drawing a portrait of Pip or Clause again, run `tools/crew/slim.py` on it, because the game loads the `.webp` files.
  - **Ship and rooms:** one script for each room in `tools/ship/`, plus `hull.py`. The top of `kit.py` explains how to run them.
  - **Command for both folders:** `uv run --no-project --python 3.11 --with bpy==5.0.1 --with numpy --with scipy --with pillow python tools/ship/bridge.py`. Add `draft out=<folder>` to a room for a quick rough picture.
  - **Watch the memory:** Drawing a character can take about 5 GB, so run one of these at a time. `tools/simulate.sh` starts up to 16 games at once and can fill 16 GB.
  - **Buttons and panels:** `godot --headless --path . -s tools/make_theme.gd`.
- **Old packing game:** It is kept only on the `archive/packing-game` branch.
- **Layout:** Game code is in `game/`, plain rules in `game/rules/` and junk data in `game/junk/` (ADR 008, repository layout and rules split).
  - **Crew and ship:** Moving characters are in `game/crew/` (ADR 023, moving crew characters) and the home screen is in `game/ship/` (ADR 024, the ship as home).
  - **Who says what:** `game/rules/story.gd` holds the chats on the ship, and `game/rules/crew_lines.gd` the short lines around a dump.
  - **Graphics levels:** `game/graphics.gd` holds everything that differs between Low, Medium and High (ADR 026, graphics levels). High is the full look.
- **Third-party code:** Do not edit `addons/gut`.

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
