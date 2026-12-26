# ADR 029: Blender on Windows

## Status

Accepted

## Date

2026-12-26

## Context

The art scripts (ADR 021, models, sounds and music made by scripts) ran in WSL. Most of their time goes on drawing with the graphics card, and Blender's quicker drawing mode, OptiX, does not start in WSL. The user asked whether Windows would be better, so three full-quality jobs were timed on the same computer:

| Job | WSL | Windows with OptiX |
| :--- | ---: | ---: |
| The captain's portrait | 43 s | 34 s |
| Pip's moving model | 6 min 27 s | 3 min 23 s |
| The ship's bridge | 76 s | 44 s |

Options:

- **Stay in WSL:** Nothing to change, but slower.
- **Copy the project to Windows,** as `tools/windows.sh` does for Godot.
- **Open the project where it is in WSL** from Blender on Windows.

## Decision

`tools/blender.sh` runs an art script in Blender on Windows, and opens the project where it is.

- **No copy:** The scripts read a few files and save a few, so they work straight in the WSL folder.
- **Quickest mode there is:** The scripts use OptiX if the graphics card has it, and CUDA if not.
- **A memory limit:** `tools/blender_guard.py` stops a script that uses more than 5.5 GB, asks for more than 9 GB, or leaves Windows with less than 1.2 GB. It will not start with less than 5.5 GB free. Drawing jobs wait for each other.
- **Cancelling:** The guard also stops the script when the command is cancelled, because Windows would let it run on.
- **Fixed versions:** The command names the exact Blender, NumPy, SciPy and Pillow that the finished art was made with.

## Rationale

- **Quicker:** The three jobs took a little over half the time in all.
- **Same look:** The pictures and Pip's finished model could not be told apart by eye, and measured almost the same.
- **Simpler than a copy:** There is nothing to bring back, and no second folder to keep in step.
- **Why it needs its own limit:** The memory box used in WSL does not reach programs on Windows.

## Consequences

- **Files change even when the look does not:** Windows arranges a character's textures differently, so remaking one changes its files. Commit them only if the look was meant to change.
- **Junk models stay in WSL:** `tools/make_junk.py` finishes in the WSL Godot, and draws nothing.
- **Still works elsewhere:** The scripts also run with plain `uv` in WSL or on another computer. `tools/AGENTS.md` has the command.
- **Needs `uv` on Windows:** The first run downloads about 400 MB.
