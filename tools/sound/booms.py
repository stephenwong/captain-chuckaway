"""The big moments: air sucked in, the three sizes of collapse, the shaken pile and the finale."""

import numpy as np

from junk import LANDINGS, splinter, tap
from kit import TAU, blank, clock, dice, gate, noise, put, ring, room, slide, sweep, tone, warm

SWELL = 0.15  # Implosion.SWELL is 0.14 s, which the phone counts as nine steps of a sixtieth.
KA_BOOM = 0.14  # The blast lets go of its flash about this long after the collapse.

# The same three sizes as the sample the owner liked: boom from high to low pitch and how fast it
# fades, then how many cracks and how far they spread.
SIZES = {
    "small": dict(high=300, low=110, fade=13, cracks=9, spread=0.13, echo=0.12, long=0.9),
    "medium": dict(high=230, low=68, fade=6.5, cracks=26, spread=0.34, echo=0.19, long=1.7),
    "huge": dict(high=180, low=42, fade=2.7, cracks=64, spread=0.85, echo=0.30, long=3.2),
}


def swell(high, low, **_):
    """Air rushes in faster and faster, then stops dead just before the hit."""
    t = clock(SWELL)
    along = t / SWELL
    air = sweep(noise(SWELL, 150, 7000), low * 5 + low * 26 * along ** 2, 1.6)
    side = sweep(noise(SWELL, 150, 7000), low * 6 + low * 30 * along ** 2, 1.6)
    rise = tone(low * 1.5 + low * 26 * along ** 1.5)
    rise = rise + 0.5 * tone(low * 3 + low * 52 * along ** 1.5)
    shape = along ** 2 * np.minimum(1, (SWELL - t) / 0.012)
    s = blank(SWELL + 0.02, stereo=True)
    put(s, 0, (2.8 * air + 0.4 * rise) * shape, 1, -0.45)
    put(s, 0, (2.8 * side + 0.4 * rise) * shape, 1, 0.45)
    return s


def collapse(high, low, fade, cracks, spread, echo, long, v=1.0):
    s = blank(long, stereo=True)
    body = min(long, 6 / fade + 0.2)
    t = clock(body)
    # The very first moment is a hard slap, so the hit is sharp even on a tiny speaker.
    put(s, 0, tap(0.02, 500, 7000, 170), 1.3)
    put(s, 0, 1.2 * warm(slide(body, high * v, low * v, 16, fade), 2.0))
    middle = np.tanh(3.2 * slide(body, high * 2.4 * v, low * 4 * v, 20, fade * 1.5))
    put(s, 0, middle, 0.55)
    for side in (-0.8, 0.8):
        put(s, 0, noise(body, low * 2, 2600) * np.exp(-t * fade * 2.2), 0.75, side)
        # Rubble: the noise is broken into lumps, so it crunches instead of hissing.
        lumps = np.maximum(0, noise(body, 8, 60)) ** 1.5
        put(s, 0, noise(body, 380, 3600) * lumps * np.exp(-t * fade * 0.95), 1.6, side)
    for _ in range(cracks):
        at = min(dice.exponential(spread / 2), spread * 1.7)
        put(s, 0.004 + at, splinter(dice.uniform(0.55, 1.5)), dice.uniform(0.25, 0.75) * np.exp(-at * 1.2),
            dice.uniform(-0.9, 0.9))
    # The metal hold itself rings a little.
    put(s, 0, ring(body, np.array([147, 221, 349, 523, 787]) * v, np.array([1, 1.2, 1.5, 2, 2.6]) * fade,
                   [0.3, 0.3, 0.22, 0.16, 0.1], 0.02))
    if long > 1:
        # The flash comes a moment after the pull, so a bigger group goes ka-BOOM.
        breath = 1 - 0.7 * np.exp(-((clock(long) - KA_BOOM + 0.03) / 0.03) ** 2)
        s *= breath[:, None]
        put(s, KA_BOOM, warm(slide(body - KA_BOOM, high * v, low * v, 14, fade * 1.1), 2.4), 1.0)
        put(s, KA_BOOM, tap(0.12, 250, 4200, 34), 1.0)
    if long > 2:
        _settle(s)
    return warm(room(s, 0.45 + 0.35 * long, echo, 200, 3500), 1.3)


def _settle(s):
    """After a huge collapse, the last of the rubble tumbles down."""
    kinds = list(LANDINGS.values())
    for i in range(9):
        at = 0.55 + 1.5 * (i / 9) ** 1.2 + dice.uniform(0, 0.09)
        put(s, at, kinds[dice.integers(len(kinds))](dice.uniform(0.7, 0.95)), 0.22 * np.exp(-at * 0.9),
            dice.uniform(-0.8, 0.8))


def pile_shaken():
    """Someone gives the whole hold a good shove: a rumble that shudders, and everything rattles."""
    long = 1.25
    s = blank(long, stereo=True)
    t = clock(long)
    shape = np.minimum(1, t / 0.05) * np.exp(-t * 2.6)
    shudder = 0.55 + 0.45 * np.sin(TAU * (13 * t - 2 * t * t))
    for side in (-0.7, 0.7):
        put(s, 0, noise(long, 70, 520) * shape * shudder, 2.2, side)
        put(s, 0, noise(long, 500, 2600) * shape * shudder ** 3, 0.5, side)
    put(s, 0, warm(tone(92 - 26 * t) * shape * shudder, 3), 0.8)
    kinds = list(LANDINGS.values())
    for i in range(17):
        at = 0.02 + 0.95 * (i / 17) ** 1.15 + dice.uniform(0, 0.04)
        put(s, at, kinds[i % len(kinds)](dice.uniform(0.85, 1.25)), 0.45 * np.exp(-at * 1.5),
            dice.uniform(-0.9, 0.9))
    return warm(room(s, 0.5, 0.2, 200, 3500), 1.4)


def drain():
    """The whole pile swirls down the hatch: a rising roar, a rattle of junk and one last slurp."""
    long = 1.55
    s = blank(long, stereo=True)
    t = clock(long)
    along = t / long
    air = sweep(noise(long, 150, 8000), 240 + 2900 * along ** 2.4, 2.2)
    water = sweep(noise(long, 150, 5000), (420 + 500 * along) * (1 + 0.35 * np.sin(TAU * (3 * t + 4 * t * t))), 5)
    siren = sum(tone((98 + 686 * along ** 2.6) * k) / k ** 1.1 for k in range(1, 7))
    swirl = (1.3 * air + 0.8 * water + 0.33 * siren) * (0.1 + 0.9 * along ** 1.6) * gate(t, 0.12, 0.012)
    turn = 0.8 * np.sin(TAU * (0.8 * t + 1.9 * t * t))
    put(s, 0, np.stack([swirl * np.sqrt(1 - turn), swirl * np.sqrt(1 + turn)], axis=1), 0.8)
    kinds = list(LANDINGS.values())
    at, i = 0.05, 0
    while at < long - 0.1:
        # Each piece sounds higher as it is squeezed through the hatch.
        side = 0.8 * np.sin(TAU * (0.8 * at + 1.9 * at * at))
        put(s, at, kinds[i % 5](0.8 + 0.75 * at), 0.3 + 0.1 * at, side)
        at, i = at + max(0.032, 0.12 - 0.075 * at), i + 1
    return warm(s, 1.4)


def core_exploded():
    """The finale: a double blast that rings the whole hold, then glass and stardust rain down."""
    long = 3.8
    s = blank(long, stereo=True)
    put(s, 0, collapse(high=230, low=44, fade=2.4, cracks=70, spread=0.9, echo=0.3, long=3.4), 1.0)
    put(s, 0.12, collapse(high=170, low=38, fade=2.0, cracks=30, spread=0.5, echo=0.3, long=3.4, v=0.9), 0.75)
    # The hold is struck like a gong.
    gong = ring(3.0, [98, 131, 196, 262, 330, 392, 523, 784, 1175], [1.6, 1.6, 1.9, 2.1, 2.4, 2.8, 3.4, 4.6, 6],
                [0.5, 0.6, 0.6, 0.55, 0.4, 0.4, 0.3, 0.2, 0.14], 0.012)
    put(s, 0, gong, 0.5)
    for side in (-0.9, 0.9):
        crash = noise(1.6, 1800, 10000) * np.exp(-clock(1.6) * 4.2)
        put(s, 0, crash, 0.4, side)
    # The core was made of light and glass. The bits fall in C major, so any tune can follow.
    notes = (4186, 3136, 2637, 2093, 1568, 1319, 1047)
    for i in range(54):
        at = 0.16 + 1.9 * (i / 54) ** 1.4 + dice.uniform(0, 0.04)
        p = notes[min(int(i / 54 * 5) + dice.integers(3), 6)]
        put(s, at, ring(0.7, [p, p * 2.76], [7, 14], [1, 0.25]), 0.16 * np.exp(-at * 0.8), dice.uniform(-1, 1))
    return warm(room(s, 1.2, 0.2, 200, 4500), 1.3)
