# Play and Test

[← Runbook](README.md)

## Play

```bash
tools/windows.sh
```

The mouse acts as a finger: click to tap, and drag to look around.

## Which Tests Do I Need?

```mermaid
flowchart TD
    A{What changed?} -->|A script| B["Its own test while you work"]
    A -->|How something looks| E["Pictures before and after"]
    A -->|Only documents| D["Quick checks"]
    B --> F["Quick checks"]
    E --> F
    F --> C["All the game tests<br/>before you commit"]
```

## Run the Quick Checks

```bash
tools/check.sh
```

This takes about a second and changes nothing. It runs three checks:

| Check | Finds | Tool |
| :--- | :--- | :--- |
| Python | Mistakes and leftovers in the art scripts | [Ruff](https://docs.astral.sh/ruff/) |
| GDScript | Wrong names, files loaded twice and very long lines in the game | The linter in [GDScript Formatter](https://github.com/GDQuest/GDScript-formatter) |
| Documents | Problems with the [documents](#check-the-documents) | Python |

`Fine` under a heading means that check passed. The first run downloads the two tools, so it needs the internet.

If the linter is wrong about a line, put this above it with the rule's name:

```gdscript
# gdlint-ignore-next-line constant-name
```

## Run the Game Tests

| Which | Command | About how long |
| :--- | :--- | :--- |
| All of them | `tools/windows.sh test` | 5 minutes |
| One file | `tools/windows.sh test test_ship` | Up to a minute or so |
| A few files | `tools/windows.sh test test_ship test_story` | Depends on the files |

The names are the files in [`tests/game/`](../../tests/game/), without `.gd`.

### Read the Result

| You see | It means | What to do |
| :--- | :--- | :--- |
| `Passing Tests` equals `Tests` | ✅ Everything passed | Carry on |
| `Failing Tests` | ❌ Something broke | Scroll up to `[Failed]`, which names the test and the line |
| `Not every test was run.` | ❌ A script has a mistake in it, so its tests were skipped | Fix the `Parse Error` just above |
| `Orphans` | ⚠️ A test left things behind | Free what it made, for example with `add_child_autofree` |

Everything is also saved in `C:\code\captain-chuckaway\.shots\test.log`.

## Check the Documents

```bash
python3 -m unittest discover -s tests
```

The quick checks already include this. By itself it needs only Python and Git, so it works on any computer. It checks three things:

| Check | Fails when |
| :--- | :--- |
| Decision records | The numbering, headings or index in `docs/adr/` do not match |
| File names | The game names a file that is missing or has different capital letters |
| Backlog | An entry breaks the backlog rules (skipped if you have no backlog) |

## Check the Balance

`tools/simulate.sh` lets five kinds of pretend player play 160 piles each, then prints how often they win. It needs Godot in WSL ([Set up](set-up.md#what-you-need)).

> [!CAUTION]
> It starts 16 games at once in WSL and can fill 16 GB of memory. Close everything else first, and do not run it on a computer with less.
>
> WSL may be set to use less than that. Look for `memory=` in `.wslconfig` in your Windows user folder. The owner's computer is set to 12 GB, so raise it to 16 GB and restart WSL before running this.

## On Any Other Computer

You need Godot 4.8 on your PATH as `godot`.

| Job | Command |
| :--- | :--- |
| Get ready, once | `godot --headless --path . --import` |
| Play | `godot --path .` |
| All the game tests | `godot --headless --path . -s addons/gut/gut_cmdln.gd` |
