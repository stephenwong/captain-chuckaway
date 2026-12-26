# 🚀 Captain Chuckaway

**Blow up the junk. Drop the core. Don't ask the captain who threw it out.**

A 3D physics puzzle for Android phones, built with Godot 4.8.

[How to play](#how-to-play) · [Play it](#play-it) · [Find your way around](#find-your-way-around) · [Runbook](docs/runbook/README.md)

| Meet the captain | Hold a group to aim | Let go to implode it | Light up the ship |
| :---: | :---: | :---: | :---: |
| ![The title screen, with the captain and a glowing core](docs/images/title.webp) | ![Six matching sofas are lit up, with arrows showing which way they will pull](docs/images/hold.webp) | ![The sofas implode in a green ring, under the words Big one](docs/images/implode.webp) | ![The crew's ship cut open, with every room lit](docs/images/ship.webp) |

## How to Play

Get the glowing core through the hatch in the floor before you run out of taps.

```mermaid
flowchart LR
    A["👀 Find 3 or more<br/>matching bits"] --> B["👆 Tap them"]
    B --> C["💥 They implode and<br/>pull things in"]
    C --> D["🪨 The pile tumbles"]
    D --> E{"Core out?"}
    E -->|Yes| F["⭐ You win"]
    E -->|No, taps left| A
    E -->|No taps left| G["🔁 Try again"]
```

| | Good to know |
| :---: | :--- |
| ✨ | **Bright junk** is ready to tap. Dull junk needs more matches. |
| 🏹 | **Arrows** show which way a group will pull the core and the treasure. |
| 🔗 | **Chains are free.** A new match of 4 or more goes off by itself. |
| ⭐ | **Three stars:** get the core out, finish with taps to spare, and save the golden toilet. |

## The Story

Somebody stole the ship's spare cores. The captain is very keen that nobody looks into it.

| ![Captain Chuckaway](docs/images/captain.webp) | ![Pip](docs/images/pip.webp) | ![Clause](docs/images/clause.webp) |
| :---: | :---: | :---: |
| **Captain Chuckaway** | **Pip** | **Clause** |
| Boasts, then gives himself away | Fixes everything, and is tired of it | Writes it all down, and takes it literally |

```mermaid
flowchart LR
    A["🛸 The ship<br/>hear the crew"] --> B["🗑️ A dump<br/>12 to beat"]
    B --> C["🔵 A core<br/>comes home"]
    C --> D["💡 A room<br/>lights up"]
    D --> A
```

## Play It

| | On Windows with WSL | On any other computer |
| :--- | :--- | :--- |
| **You need** | The [set-up steps](docs/runbook/set-up.md) | [Godot 4.8](https://godotengine.org/) on your PATH as `godot` |
| **Once** | | `godot --headless --path . --import` |
| **Play** | `tools/windows.sh` | `godot --path .` |
| **Quick checks** | `tools/check.sh` | `tools/check.sh`, on 64-bit Linux |
| **Test** | `tools/windows.sh test` | `godot --headless --path . -s addons/gut/gut_cmdln.gd` |

The mouse acts as a finger. To put it on a phone, follow [the phone steps](docs/runbook/phone.md), which are written for Windows with WSL.

## Find Your Way Around

```mermaid
flowchart LR
    P["captain-chuckaway"] --> G["🎮 game/<br/>the game itself"]
    P --> T["✅ tests/<br/>checks that it works"]
    P --> O["🎨 tools/<br/>scripts that make the art and sound"]
    P --> D["📖 docs/<br/>how and why"]
    G --> G1["play/ pieces/ junk/<br/>the pile"]
    G --> G2["title/ ship/ crew/<br/>the screens and people"]
    G --> G3["rules/<br/>the rules and the words"]
    G --> G4["world/ heroes/ fx/ ui/ audio/<br/>looks, buttons and sound"]
    D --> D1["runbook/<br/>how to do each job"]
    D --> D2["adr/<br/>why it was built this way"]
```

| I want to… | Go to |
| :--- | :--- |
| Do a job step by step, such as testing or building | [Runbook](docs/runbook/README.md) |
| Change the code | [AGENTS.md](AGENTS.md), for people as well as AI agents |
| Know why something is the way it is | [Decision records](docs/adr/README.md) |
| Remake some art or sound | [Art and sound](docs/runbook/art-and-sound.md) |

## What It Is Made With

| Part | Choice |
| :--- | :--- |
| Engine | Godot 4.8, with its Mobile renderer |
| Physics | Jolt, which is built into Godot |
| Code | GDScript, with a type on everything |
| Tests | [GUT](https://github.com/bitwes/Gut) for the game, Python for the documents |
| Art and sound | Python scripts and Blender |
| Phones | 64-bit Android, limited to a steady 60 frames a second |
