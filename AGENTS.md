# Captain Chuckaway

Android 3D physics puzzle built with Godot 4.8: implode matching junk to drop a core through a hatch. The requirements are in `working-docs/captain-chuckaway-product-requirements-document.md`.

## Run and Test

Needs Godot 4.8 on the PATH as `godot`, and Python 3.

- **First run on a fresh clone:** `godot --headless --path . --import`
- **Play it:** `godot --path .` (the mouse acts as a finger)
- **Game tests:** `godot --headless --path . -s addons/gut/gut_cmdln.gd` runs everything in `tests/game/`.
- **Document checks:** `python3 -m unittest discover -s tests`
- **Simulated games:** `tools/simulate.sh` plays 160 practice piles for each kind of simulated player, to check balance.
- **Remaking the looks and sounds:** Only needed to change them, since the finished files are in the project (ADR 021, models, sounds and music made by scripts).
  - **Sound effects:** `uv run tools/sound/make_sfx.py`, then check them with `tools/sound/measure.py`.
  - **Music:** `tools/make_music.py`. **Junk models:** `tools/make_junk.py`, which needs a Python with Blender (`bpy`).
  - **Captain portraits:** `tools/make_captain.py`, which needs Blender's Python too.
  - **Buttons and panels:** `godot --headless --path . -s tools/make_theme.gd`.
- **Old packing game:** It is kept only on the `archive/packing-game` branch.
- **Layout:** Game code is in `game/`, plain rules in `game/rules/` and junk data in `game/junk/` (ADR 008, repository layout and rules split).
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
