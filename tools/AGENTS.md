# Tools

These scripts make the game's art, sound and music. They are only needed to change them, since the finished files are in the project (ADR 021, models, sounds and music made by scripts).

- **They overwrite real files:** Most save straight over the finished art in `game/`. The room scripts take `draft out=<folder>` to try something safely.
- **Saved art stays in the history for good:** Commit new art once it is finished and approved, not after every try.
- **Changing a shared kit can change art you did not mean to touch:** Compare a picture from before and after.

## How to Make Each Thing

- **Sound effects:** `uv run tools/sound/make_sfx.py`, then check them with `tools/sound/measure.py`.
- **Music:** `tools/make_music.py`. **Junk models:** `tools/make_junk.py`. It also needs Godot in WSL, so run it with the WSL command below.
- **Title letters:** `tools/make_logo.py`.
- **Captain portraits:** `tools/make_captain.py`, once for each mood.
- **Pip, Clause and the moving crew:** the `make_` scripts in `tools/crew/`. `make_captain_model.py` makes the captain's moving model, and `crew_kit.py` and `crew_bake.py` hold the shared tools. After drawing a portrait of Pip or Clause again, run `tools/crew/slim.py` on it, because the game loads the `.webp` files.
- **Ship and rooms:** one script for each room in `tools/ship/`, plus `hull.py`. The top of `kit.py` explains how to run them.
- **Running anything that uses Blender:** `tools/blender.sh tools/ship/bridge.py`. It uses Blender on Windows, which is about twice as quick as in WSL (ADR 029, Blender on Windows). Add `draft out=<folder>` to a room for a quick rough picture.
- **The same in WSL or on another computer:** `uv run --no-project --python 3.11 --with bpy==5.0.1 --with numpy --with scipy --with pillow python tools/ship/bridge.py`. Nothing limits its memory there.
- **Watch the memory:** Drawing a character can take about 5 GB. `tools/blender.sh` runs one job at a time and limits its memory, so do not run the WSL command beside it. `tools/simulate.sh` starts up to 16 games at once and can fill 16 GB.
- **Buttons and panels:** `godot --headless --path . -s tools/make_theme.gd`.
