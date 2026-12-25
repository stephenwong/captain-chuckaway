# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy", "scipy"]
# ///
"""Makes every sound effect in game/audio/sfx from scratch.

Run it with `uv run tools/sound/make_sfx.py`. Add names to make only those, for example
`make_sfx.py boom_huge win`. Nothing is recorded or copied, so no sound needs a licence.
"""

import sys
import zlib
from concurrent.futures import ProcessPoolExecutor
from functools import partial
from pathlib import Path

import booms
import junk
import kit
import tunes

OUT = Path(__file__).resolve().parents[2] / "game" / "audio" / "sfx"
LOOPS = ("hum", "core_low", "core_middle", "core_high")
NUDGES = (1.0, 0.93, 1.08)


def recipes():
    """Every sound by name. Sounds that end in _1, _2 and so on are versions of the same one."""
    book = {
        "hum": tunes.hum,
        "core_low": partial(tunes.core_hum, (60, 67, 72), 0.5, 0.05),
        "core_middle": partial(tunes.core_hum, (72, 76, 79, 84), 1.0, 0.06),
        "core_high": partial(tunes.core_hum, (84, 88, 91, 96), 3.0, 0.10),
        "refuse": tunes.refuse, "big": tunes.big, "rescue": tunes.rescue, "win": tunes.win, "lose": tunes.lose,
        "pile_shaken": booms.pile_shaken, "core_dropped": tunes.core_dropped,
        "drain": booms.drain, "core_exploded": booms.core_exploded, "toilet_beamed": tunes.toilet_beamed,
        "toilet_flushed": tunes.toilet_flushed, "ui_tap": tunes.ui_tap, "ui_back": tunes.ui_back,
        "whoosh": tunes.whoosh,
    }
    for size in range(3, 13):
        book[f"press_{size - 2}"] = partial(tunes.press, size)
    for step in range(8):
        book[f"chain_{step + 1}"] = partial(tunes.chain, step)
    for number in (1, 2, 3):
        book[f"star_{number}"] = partial(tunes.star, number)
    for size, how in booms.SIZES.items():
        book[f"swell_{size}"] = partial(booms.swell, **how)
        for i, nudge in enumerate(NUDGES):
            book[f"boom_{size}_{i + 1}"] = partial(booms.collapse, **how, v=nudge)
    for kind in junk.LANDINGS:
        for i, nudge in enumerate(NUDGES):
            book[f"land_{kind}_{i + 1}"] = partial(junk.LANDINGS[kind], nudge)
        for i, nudge in enumerate(NUDGES[:2]):
            book[f"implode_{kind}_{i + 1}"] = partial(junk.IMPLODES[kind], nudge)
    return book


def make(name):
    kit.seed(zlib.crc32(name.encode()))
    is_loop = name in LOOPS
    sound = kit.finish(recipes()[name](), target=-20.0 if is_loop else -16.0, is_loop=is_loop)
    kit.save(OUT / f"{name}.wav", sound)
    return name


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    wanted = sys.argv[1:] or list(recipes())
    with ProcessPoolExecutor() as team:
        for done in team.map(make, wanted):
            print(done)
