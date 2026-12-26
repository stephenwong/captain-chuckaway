# ADR 028: Quick Checks with Ruff and a GDScript Linter

## Status

Proposed

## Date

2026-12-26

## Context

The game's tests take about five minutes, and nothing looked for simple mistakes before them. The Python art scripts had no checks at all. The user asked whether tools written in Rust could help.

Options tried on this project:

- **Ruff**, for the Python scripts.
- **GDQuest's GDScript Formatter 0.28.0**, as a linter and as a formatter.
- **ty**, **typos** and **lychee**, for types, spelling and links.

## Decision

`tools/check.sh` runs Ruff, the linter in GDScript Formatter, and the document checks.

- **Mistakes only:** Neither tool may rewrite a file. `ruff.toml` holds the rules for Python.
- **Fixed versions:** The script names the exact version of both. It also checks that the downloaded linter is the same file that was tried.
- **Not in the repository:** `uv` fetches Ruff, and the linter is kept in the user's cache folder.

## Rationale

- **Quick:** All three checks finish in about a second, so there is no reason to skip them.
- **No formatter:** It would have changed 115 of 132 scripts, and its own safety check failed on `pile.gd`.
- **`private-access` is off:** All 62 of its complaints about the game and tools were a class setting up its own new object, and the tests look inside the game on purpose.
- **Lines up to 140 characters:** A lower limit would mean rewrapping about 40 lines that read well.
- **Others left out:** typos gave mostly false alarms, lychee is a 75 MB download, and ty can be looked at again later.

## Consequences

- **Run it before the game's tests:** It does not replace them.
- **One kind of computer:** The script fetches the linter for 64-bit Linux, which covers WSL. Another system needs its own download.
- **First run needs the internet:** After that, both tools are already there.
- **Updating a tool:** Change its version in `tools/check.sh`, and the checksum as well for the linter. New rules may find new things.
