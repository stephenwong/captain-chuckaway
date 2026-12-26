# When Things Go Wrong

[← Runbook](README.md)

## Tests and Godot

| What you see | Likely reason | What to do |
| :--- | :--- | :--- |
| `Put the official Windows Godot 4.8 in…` | Godot is not where the script looks | Follow [Set up](set-up.md) |
| `… has other things in it, so it was left alone.` | `C:\code\captain-chuckaway` is not the script's copy | Move what is in there somewhere else |
| `There is no test called…` | The name is wrong | Use a file name from `tests/game/`, without `.gd` |
| `Not every test was run.` | A script has a mistake in it | Fix the `Parse Error` just above |
| Nothing happens for a while | Another run is still going, and they take turns | Wait for it |
| A new picture or sound does not show | The copy holds an old version | Delete `C:\code\captain-chuckaway\.godot`, then run again |
| It works on Windows but not on the phone | A file name has the wrong capital letters | Run the [document checks](play-and-test.md#check-the-documents) |

## Quick Checks

| What you see | Likely reason | What to do |
| :--- | :--- | :--- |
| `uvx: command not found` | `uv` is not installed | [Install it](https://docs.astral.sh/uv/) |
| `FAILED` and `checksum did NOT match` | The linter's download is broken or has changed | Try again. If it still fails, do not use the file |
| `No such file or directory` under GDScript | The linter could not be downloaded | Check the internet and run it again |

## Memory

| What you see | Likely reason | What to do |
| :--- | :--- | :--- |
| The computer slows down or freezes | Too many heavy jobs at once | Stop one, and check the memory below |
| A job ends with `Killed`, `137` or `143` | It was stopped, often because memory ran out | Close other programs and run it again by itself |
| `tools/blender.sh` says `Only … is free`, `Stopped, because it used …` or `MemoryError` | Windows is short of memory, or the script asked for too much | Close other programs. For `MemoryError`, try a draft or a coarser sculpt |

See how much is free in WSL:

```bash
free -h
```

See how many MB are free in Windows:

```bash
powershell.exe -NoProfile -Command "[int]((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1024)"
```

WSL and Windows share the same memory, so what one uses is gone for the other.

| Before you run | Have this much free |
| :--- | :--- |
| `tools/blender.sh` | About 6 GB in Windows |
| `tools/simulate.sh` | Up to 16 GB in WSL. See [Check the balance](play-and-test.md#check-the-balance) |
| `tools/windows.sh` | About 2.5 GB in Windows |

## Phone

```mermaid
flowchart TD
    A{"Does it connect?"} -->|No| B{"Same Wi-Fi, and<br/>phone awake?"}
    B -->|No| C[Fix that and try again]
    B -->|Yes| D["It may have restarted.<br/>Plug it in and turn on 5555 again"]
    A -->|Yes| E{"Does it install?"}
    E -->|Yes| F[Check the save]
    E -->|No| G[Look up the message below]
```

| What you see | Likely reason | What to do |
| :--- | :--- | :--- |
| `cannot connect` or `offline` | The phone restarted or changed address | See [Connect the phone](phone.md#2-connect-the-phone) |
| `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | The app was signed with another key | Find the first key. Do **not** uninstall, because that deletes the save |
| `No such file or directory` when you install | `adb` was given a WSL path | Copy the app to a Windows folder first |
| `run-as: …` with `not debuggable` in it | It is not a test build | Its save cannot be read this way |

## Undo a Change

| It is… | Command |
| :--- | :--- |
| Not committed, and you want it gone for good | `git restore <file>` |
| Committed, pushed or not | `git revert <commit>` |

> [!CAUTION]
> `git restore` cannot be undone. Look at `git diff <file>` first.
