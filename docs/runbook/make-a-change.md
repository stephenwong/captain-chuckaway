# Make a Change

[← Runbook](README.md)

```mermaid
flowchart TD
    A["Check the backlog"] --> B["Change the code<br/>and its tests"]
    B --> C{"All tests pass?"}
    C -->|No| B
    C -->|Yes| D{"Does it look right?"}
    D -->|No| B
    D -->|Yes| E["Update the guides<br/>and decision records"]
    E --> F["Show the owner<br/>the files and message"]
    F -->|Approved| G["Commit and push"]
    G --> H["Try it on a phone"]
```

## Steps

| Step | What to do | More |
| :--- | :--- | :--- |
| 1. Look first | See whether the idea is in the backlog, the owner's private list in `working-docs/backlog/`. Skip that if you do not have it. Then find the right folder. | [AGENTS.md](../../AGENTS.md#where-things-are) |
| 2. Change it | Change the tests along with the code. | [Code rules](../../AGENTS.md#writing-code) |
| 3. Test it | Run its own tests as you go, then `tools/check.sh`, then all of the tests. | [Play and test](play-and-test.md) |
| 4. Look at it | Compare pictures from before and after. | [Take pictures](take-pictures.md) |
| 5. Write it down | Add a decision record if one is needed. | [Below](#write-a-decision-record) |
| 6. Get a second opinion | Have someone who did not write it read a large change. | |
| 7. Commit it | Get the owner's approval first. | [Below](#commit-and-push) |

## Add or Move a File

| Job | Remember |
| :--- | :--- |
| New script or shader | Godot makes a `.uid` file for it, but only in the Windows copy. Bring it back and commit both. |
| New picture, sound or model | The same, but the file is called `.import`. |
| Moved file | Use `git mv`, and take its `.uid` or `.import` file along. |
| Old path | Search for it in the `.gd`, `.tscn`, `.tres` and `.md` files, `project.godot` and `export_presets.cfg`. |
| New folder of pictures, models or effects | If the ship or the pile loads them while it is running, add the folder to `_ALSO` in [`curtain.gd`](../../game/ui/curtain.gd), or the game stutters. Each subfolder needs its own entry. |

After a test run, this brings back the `.uid` or `.import` file of everything new:

```bash
git ls-files --others --exclude-standard | while read -r f; do for e in uid import; do n="/mnt/c/code/captain-chuckaway/$f.$e"; [ ! -f "$n" ] || cp "$n" "$f.$e"; done; done
```

## Write a Decision Record

A decision record (ADR) says why something was built the way it was.

```mermaid
flowchart LR
    A{"Is it on the list of<br/>reasons to write one?"} -->|No| B[Say so when you finish]
    A -->|Yes| C{"Does it change an<br/>accepted decision?"}
    C -->|No| D[Write a new one]
    C -->|Yes| E["Write a new one, and mark<br/>the old one as superseded"]
    D --> F[Add it to the index]
    E --> F
```

The list, the index and the rules are in [docs/adr/](../adr/README.md). Copy [the template](../adr/000-template.md) to start.

## Commit and Push

1. **See what changed:**

   ```bash
   git status --short
   ```

2. **Look for things that must stay private:** The project is public, so check for keys, passwords, saves and stray files.
3. **Add each file by name:** Never use `git add .`, which picks up strays.
4. **Write a short message** like this one, with the first line at 72 characters or fewer:

   ```text
   fix(ship): 🐛 Place the ship's core sockets right from the first frame

   - Switch smoothing off before the ship adds its parts
   ```

   | Start | Use it for |
   | :--- | :--- |
   | `feat: ✨` | Something new |
   | `fix: 🐛` | A mistake put right |
   | `refactor: ♻️` | Tidier code that does the same thing |
   | `test: ✅` | Tests only |
   | `docs: 📝` | Documents only |
   | `chore: 🔧` | Tools and settings |

5. **Commit and push** once the owner has approved the files and the message.

> [!IMPORTANT]
> Finished pictures, models and sounds stay in the history for good, even after they are deleted. Commit them once, when they are approved.
