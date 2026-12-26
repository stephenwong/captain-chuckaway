# ADR 027: Folders by Feature

## Status

Accepted

## Date

2026-12-26

## Context

`game/` had grown to 17 loose files and `game/ui/` to 88 in one folder, so it was hard to see what belonged together. ADR 008 (repository layout and rules split) says where rules, junk and tests go, but not where the rest of the game goes.

## Decision

This adds to ADR 008, which still stands.

- **One folder for each feature:** A scene, its script, its shaders and its own small pictures sit together, such as `game/play/` for the pile screen, `game/ship/` and `game/title/`.
- **Things in a pile:** `game/pieces/` holds the junk body, core, treasure and rescue beam, because the title and the menus show them too.
- **`game/ui/` is sorted by where a part is seen:** `hud/` during a dump, `results/` after it, `menus/` for the panels, `talk/` for speech bubbles. `icons/` and `theme/` serve them all.
- **Shared by two or more:** A part used in several places goes in the closest folder above them, such as `game/ui/toy_button.gd`.
- **Loose in `game/`:** Only `settings.gd` and `graphics.gd`, which every screen uses.
- **Scripts that make art:** They all live in `tools/`, never in `game/`.

## Rationale

- **By feature, not by file type:** A change usually touches one feature, so its files should be side by side. This is also what the Godot documentation suggests.
- **Names stay:** Scripts are found by `class_name`, so moving them changes few references. Files kept their names, so older notes still make sense.

## Consequences

- **Portraits stay in `game/ui/captain/`, `pip/` and `clause/`:** The art scripts and the scene loader name those folders.
- **`Curtain` loads some folders early by name:** It does not look inside their subfolders, so a new subfolder there has to be added to its list.
- **Older accepted records name old paths:** They are left as they were written.
