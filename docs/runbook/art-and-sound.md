# Art and Sound

[← Runbook](README.md)

Scripts make every model, picture, sound and tune. You only need this page to change one, because the finished files are already in the project.

```mermaid
flowchart LR
    A[Change the script] --> B[Make a quick draft] --> C{Good?}
    C -->|No| A
    C -->|Yes| D[Make the real one] --> E[See it in the game] --> F{Approved?}
    F -->|No| A
    F -->|Yes| G[Commit it once]
```

## What Makes What

| To change | Script | Needs Blender |
| :--- | :--- | :---: |
| 🔊 Sound effects | `tools/sound/make_sfx.py` | |
| 🎵 Music | `tools/make_music.py` | |
| 🔘 Buttons and panels | `tools/make_theme.gd` | |
| 🛋️ Junk models | `tools/make_junk.py` | ✔ |
| 🔤 Title letters | `tools/make_logo.py` | ✔ |
| 🧑‍✈️ Captain | `tools/make_captain.py` and `tools/crew/make_captain_model.py` | ✔ |
| 🔧 Pip | `tools/crew/make_pip.py`, then `slim.py`, and `make_pip_model.py` | ✔ |
| 🤖 Clause | `tools/crew/make_clause.py`, then `slim.py`, and `make_clause_model.py` | ✔ |
| 🚀 Ship and rooms | `tools/ship/`, one script for each room | ✔ |

The commands are in [tools/AGENTS.md](../../tools/AGENTS.md) and at the top of each script. Three things to know:

| Part | Note |
| :--- | :--- |
| Blender | `tools/blender.sh` runs it on Windows. It does not need installing, because `uv` fetches it. |
| `slim.py` | It makes the small portraits that the game loads. Without it, the old ones still show. |
| Buttons and junk | These two need Godot in WSL, so they do not use `tools/blender.sh`. See [Set up](set-up.md#what-you-need). |

## Try a Room Safely

Most scripts save straight over the finished art. The room scripts can make a small, quick draft somewhere else:

```bash
tools/blender.sh tools/ship/bridge.py draft out=/tmp/bridge
```

Leave out `draft` and `out=` to draw the real pictures over the finished ones. A room takes about a minute, and a moving character four to five. The first run of a room can take a few minutes, while the graphics card gets ready.

## Before You Start

| Check | Why |
| :--- | :--- |
| 🧠 At least 6 GB of memory is free in Windows | Drawing one character can take about 5 GB. The command refuses to start with less than 5.5 GB. |
| 🐢 `tools/simulate.sh` is not running | Both at once can freeze the computer. `tools/windows.sh` is fine, and drawing jobs wait for each other. |
| 📸 You have a "before" picture | A change to a shared kit can change other art too. |
| ✍️ New words are approved | The crew's lines are part of the story. |
