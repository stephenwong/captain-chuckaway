# Captain Chuckaway

A 3D physics puzzle for Android, built with Godot 4.8. Tap matching junk to make it implode, and drop the lost core through the hatch.

The captain says somebody stole his ship's spare cores. Beat twelve rubbish dumps to bring them home, light up the ship and find out who really threw them out.

## Play It

You need [Godot 4.8](https://godotengine.org/) on your PATH as `godot`.

```bash
godot --headless --path . --import
```

```bash
godot --path .
```

The first command is only needed once. The mouse acts as a finger.

## Run the Tests

```bash
godot --headless --path . -s addons/gut/gut_cmdln.gd
```

```bash
python3 -m unittest discover -s tests
```

## Find Your Way Around

- **`AGENTS.md`:** Where everything is and how to work on it, for people as well as AI agents.
- **`docs/adr/`:** Why things are built the way they are.
- **`game/`, `tests/` and `tools/`:** The game, its tests, and the scripts that make its art and sound.
