# Runbook

Every job that comes up while working on Captain Chuckaway, step by step.

## What Do You Want to Do?

| I want to… | Quick command | Full steps |
| :--- | :--- | :--- |
| 🧰 Set up a computer | | [Set up](set-up.md) |
| ▶️ Play the game | `tools/windows.sh` | [Play and test](play-and-test.md#play) |
| ⚡ Look for simple mistakes | `tools/check.sh` | [Play and test](play-and-test.md#run-the-quick-checks) |
| ✅ Run all the tests | `tools/windows.sh test` | [Play and test](play-and-test.md#run-the-game-tests) |
| 📸 Take pictures of a screen | `tools/windows.sh <script.gd>` | [Take pictures](take-pictures.md) |
| 📦 Build the phone app | `tools/windows.sh apk Ship` | [Phone](phone.md#1-build-the-app) |
| 📱 Put it on a phone | | [Phone](phone.md) |
| ⏱️ Check the speed on a phone | | [Phone](phone.md#check-the-speed) |
| ✏️ Change something and commit it | | [Make a change](make-a-change.md) |
| 🎨 Remake art, sound or music | `tools/blender.sh <script.py>` for art | [Art and sound](art-and-sound.md) |
| 🆘 Fix something that broke | | [When things go wrong](when-things-go-wrong.md) |

## Which Godot?

```mermaid
flowchart LR
    A{Which computer?} -->|Windows with WSL| B["tools/windows.sh<br/>uses Windows Godot<br/>and the graphics card"]
    A -->|Any other| C["godot --path .<br/>uses the Godot<br/>on your PATH"]
```

These pages use `tools/windows.sh`. [Play and test](play-and-test.md#on-any-other-computer) has the plain `godot` commands for playing and testing. The picture and phone steps are only written for Windows with WSL.

## Three Rules for Every Job

| Rule | Why |
| :--- | :--- |
| 🐢 **One heavy job at a time** | Blender and `tools/simulate.sh` can fill the memory and freeze the computer. `tools/windows.sh` uses little, so it can run beside one of them. |
| 🚫 **Never edit `C:\code\captain-chuckaway`** | It is only a copy. The next run overwrites it. |
| 💾 **Back up the save before touching a phone app** | A lost save cannot be brought back. |
