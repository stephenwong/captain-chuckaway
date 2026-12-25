"""Small sounds, notes and jingles. Everything with a pitch is in C major, like the music."""

import numpy as np

from junk import helmet_lands, rocket_lands, tap
from kit import (TAU, blank, clock, dice, gate, hz, noise, pluck, put, ring, room, slide, sweep,
                 tone, warm)

C_MAJOR = (0, 2, 4, 5, 7, 9, 11)
TICK_GAP = 0.046
STAR_SIZE = 6


def scale(step, first=60):
    """The key number of a step up the C major scale from middle C."""
    return first + 12 * (step // 7) + C_MAJOR[step % 7]


def bell(note, seconds=1.2, bright=1.0):
    """A tapped bottle: pure at the bottom with a glassy edge."""
    f = hz(note)
    s = ring(seconds, [f, f * 1.003, f * 2.0, f * 2.76, f * 5.4, f * 8.9], [4.5, 5, 7, 10, 19, 34],
             [0.8, 0.5, 0.3 * bright, 0.42 * bright, 0.22 * bright, 0.1 * bright])
    put(s, 0, tap(0.008, 2000, 9000, 500), 0.25 * bright)
    return s


# Pressing
def press(size):
    """One tick for each piece, climbing the scale. A big group ends on a bright ting."""
    s = blank(size * TICK_GAP + (1.3 if size >= STAR_SIZE else 0.35), stereo=True)
    for i in range(size):
        f = hz(scale(4 + i))
        tick = ring(0.16, [f, f * 2.76, f * 5.4], [30, 44, 70], [1, 0.42, 0.2])
        # A bigger group gets fuller ticks, with a soft octave under them.
        tick += min(size, 12) / 12 * 0.6 * ring(0.16, [f / 2, f / 2 * 2.76], [24, 40], [1, 0.3])
        put(tick, 0, tap(0.005, 1500, 8000, 700), 0.35)
        put(s, i * TICK_GAP, tick, 0.55 + 0.45 * i / size, 0.5 * (-1) ** i)
    if size >= STAR_SIZE:
        at = size * TICK_GAP
        for note, late, side in ((91, 0, -0.3), (96, 0.045, 0.3), (103, 0.09, 0)):
            put(s, at + late, bell(note, 1.1), 0.42, side)
    return room(s, 0.5, 0.12, 600, 6000)


def hum():
    """The soft hum while a finger is down. Every pitch fits a whole number of times in 2 s."""
    t = clock(2.0)
    s = blank(2.0, stereo=True)
    for f, size, side in ((131, 0.7, 0), (196, 0.55, -0.5), (262, 1.0, 0.4), (392, 0.65, -0.6),
                          (523.5, 0.5, 0.6), (784, 0.22, -0.3), (1046.5, 0.12, 0.3)):
        pulse = 1 + 0.25 * np.sin(TAU * (4 if f < 300 else 6) * t + f)
        put(s, 0, (np.sin(TAU * f * t) + 0.5 * np.sin(TAU * (f + 1.5) * t)) * pulse, size, side)
    return s


def core_hum(notes, pulse, breath, seconds=4.0):
    """A glassy hum with no join. Pitches are rounded to fit the loop a whole number of times."""
    t = clock(seconds)
    s = blank(seconds, stereo=True)
    for i, note in enumerate(notes):
        f = round(hz(note) * seconds) / seconds
        for off, size in ((0, 1.0), (0.5, 0.6), (-0.75, 0.45)):
            swell = 0.62 + 0.38 * np.sin(TAU * pulse * t + i * 2.1 + off)
            wave = np.sin(TAU * (f + off) * t) + 0.16 * np.sin(TAU * round(f * 2.76) * t)
            put(s, 0, wave * swell, size / (1 + 0.35 * i), dice.uniform(-0.8, 0.8))
    high = hz(notes[-1])
    for side in (-0.8, 0.8):
        put(s, 0, noise(seconds, high * 0.94, high * 1.06), breath, side)
    return s


# Saying no
def refuse():
    """A soft nuh-uh: a round voice that drops, with a wooden tock behind each part."""
    s = blank(0.5)
    for at, start, end, size in ((0, 235, 215, 0.9), (0.135, 180, 150, 1.0)):
        t = clock(0.125)
        f = np.linspace(start, end, len(t))
        voice = sum(tone(f * k) / k for k in range(1, 16))
        said = sum(sweep(voice, np.full(len(t), p), q) * a for p, q, a in ((610, 5, 1), (1180, 7, 0.55), (2450, 8, 0.2)))
        put(s, at, said * gate(t, 0.014, 0.05), 0.5 * size)
        put(s, at, ring(0.12, [start * 2.1, start * 4.9, start * 8.2], [44, 60, 85], [1, 0.5, 0.25]), 0.55 * size)
    return room(s, 0.25, 0.1, 300, 3000)


# Chains
def chain(step):
    """The next note up the scale. Later notes gather a fifth, an octave and stardust."""
    s = blank(1.5, stereo=True)
    note = scale(step, 72)
    put(s, 0, bell(note, 1.4), 1.0, -0.1)
    put(s, 0, pluck(1.0, hz(note - 12), 0.75, 0.996), 0.7, 0.2)
    put(s, 0, brass(note - 12, 0.32, 0.8), 0.28)
    if step >= 1:
        put(s, 0.03, bell(note + 7 if step % 7 not in (6,) else note + 5, 1.2, 0.8), 0.4, 0.5)
    if step >= 3:
        put(s, 0.06, bell(note + 12, 1.1, 0.8), 0.45, -0.5)
    for i in range(2 * step):
        put(s, 0.08 + 0.035 * i, bell(scale(step + 2 * i % 9, 84), 0.5), 0.13, (-1) ** i * 0.8)
    return room(s, 0.8, 0.18, 500, 6000)


# Good news
def big():
    """Glitter thrown up by a big group. It waits a moment, so it follows the boom."""
    s = blank(1.6, stereo=True)
    for i in range(9):
        note = (84, 91, 88, 96, 93, 100, 96, 103, 108)[i]
        put(s, 0.2 + 0.042 * i, bell(note, 0.9), 0.75 - 0.05 * i, 0.85 * (-1) ** i)
    return room(s, 0.9, 0.22, 700, 7000)


def rescue():
    """A friendly chime that offers help: up, up, and a little shimmer."""
    s = blank(1.9, stereo=True)
    for at, note, side in ((0, 76, -0.4), (0.11, 79, 0), (0.22, 84, 0.4)):
        put(s, at, bell(note, 1.5), 0.9, side)
        put(s, at, pluck(0.9, hz(note - 12), 0.7), 0.4, -side)
    for i, note in enumerate((88, 91, 96, 100)):
        put(s, 0.36 + 0.05 * i, bell(note, 0.8), 0.24, 0.8 * (-1) ** i)
    return room(s, 0.9, 0.2, 500, 6500)


def star(number):
    """Three rising notes. The third is the end of the win tune, with everything ringing."""
    s = blank(2.4 if number == 3 else 1.3, stereo=True)
    note = (76, 79, 84)[number - 1]
    put(s, 0, tap(0.02, 1500, 9000, 200), 0.5)
    put(s, 0, slide(0.18, 520, 170, 32, 22), 0.55)
    put(s, 0, bell(note, 1.6), 1.0)
    put(s, 0, brass(note - 12, 0.4 if number < 3 else 1.1, 0.9), 0.4, 0.2)
    put(s, 0, pluck(1.1, hz(note - 12), 0.8), 0.5, -0.3)
    if number >= 2:
        put(s, 0.04, bell(note + 12, 1.2), 0.45, 0.5)
    if number == 3:
        for other in (76, 79, 88, 91):
            put(s, 0.02, bell(other, 2.0), 0.42, dice.uniform(-0.8, 0.8))
        put(s, 0, brass(67, 1.1, 0.7), 0.3, -0.5)
        put(s, 0, brass(64, 1.1, 0.7), 0.3, 0.5)
        for i in range(16):
            put(s, 0.12 + 0.045 * i, bell(scale(i, 84), 0.6), 0.2 * 0.95 ** i, 0.9 * (-1) ** i)
    return room(s, 1.0, 0.2, 500, 6500)


# Brass
def brass(note, seconds, blow=1.0, flat=0.0, crack=0.0):
    """A dented horn. It slides up into the note, gets brighter as it is blown, and wavers."""
    t = clock(seconds)
    let_go = min(0.35 * seconds, 0.3)
    push = np.minimum(1, t / 0.03) * (0.5 + 0.3 * np.exp(-t * 11) + 0.2 * np.exp(-t * 1.6))
    push = push * np.clip((t[-1] - t) / let_go, 0, 1) ** 1.3
    bend = flat - 0.9 * np.exp(-t * 38) + 0.16 * np.sin(TAU * 5.6 * t) * np.minimum(1, t / 0.35)
    # A cracked note jumps to the wrong one for a moment.
    bend = bend + crack * ((t > 0.02) & (t < 0.075))
    f = hz(note) * 2 ** (bend / 12)
    s = np.zeros_like(t)
    for k in range(1, 15):
        if hz(note) * k < 9000:
            s += tone(f * k, k) / k ** 0.75 * np.clip(push * blow * 2.1 - 0.13 * k, 0, 1)
    s += 0.12 * noise(seconds, 900, 4000) * np.exp(-t * 26)
    return s * push / 3


def bin_lid(seconds=1.4):
    """A bin lid used as a cymbal."""
    pitches = np.array([523, 811, 1283, 1787, 2593, 3371, 4517, 5903, 7411])
    s = ring(seconds, pitches, np.linspace(5, 9, 9), np.linspace(0.6, 0.25, 9), 0.03)
    return 0.4 * s + noise(seconds, 2600, 11000) * np.exp(-clock(seconds) * 5.5)


def ta_da(s, at, size=1.0):
    """A short ta, then a proud daaa. One horn comes in late and flat, and one note cracks."""
    for note, flat, late, side in ((67, 0.0, 0, -0.5), (64, -0.18, 0.012, 0.5), (60, 0.05, 0, 0), (48, 0, 0.004, 0)):
        put(s, at + late, brass(note, 0.17, 1.1, flat), size * (0.9 if note > 50 else 1.1), side)
    for note, flat, late, side, crack in ((72, 0.06, 0, -0.5, 4), (67, -0.32, 0.055, 0.6, 0), (64, 0.1, 0.01, 0.2, 0),
                                          (76, -0.12, 0.03, -0.2, 0), (48, 0, 0, 0, 0), (36, 0.08, 0.01, 0, 0)):
        put(s, at + 0.2 + late, brass(note, 1.25, 1.2, flat, crack), size * (0.85 if note > 50 else 1.15), side)


def win():
    """The scrapyard band says ta-da, nearly together."""
    s = blank(2.6, stereo=True)
    ta_da(s, 0)
    for at, size in ((0, 0.6), (0.2, 1.0)):
        put(s, at, slide(0.35, 260, 82, 26, 12), 1.4 * size)
        put(s, at, tap(0.04, 700, 6000, 90), 0.8 * size)
    put(s, 0.205, bin_lid(1.8), 0.5, 0.4)
    for i, note in enumerate((84, 88, 91, 96, 100, 103)):
        put(s, 0.32 + 0.055 * i, bell(note, 1.0), 0.32, 0.8 * (-1) ** i)
    # The last bolt drops off the tuba.
    for i, at in enumerate((1.62, 1.75, 1.83, 1.88)):
        put(s, at, rocket_lands(1.25), 0.42 * 0.7 ** i, 0.5)
    return warm(room(s, 0.8, 0.2, 300, 5000), 1.3)


def lose():
    """An old engine turns over, coughs twice, wheezes and lets go of a bolt."""
    s = blank(1.95, stereo=True)
    at, gap = 0.0, 0.085
    for i in range(9):
        # Each chug is a thump, a rasp and a bit of loose tin.
        size = (0.55, 0.75, 0.9, 1.0, 1.15, 0.95, 0.8, 0.6, 0.45)[i]
        put(s, at, warm(slide(0.17, 250 - 10 * i, 105 - 5 * i, 30, 21), 2.5), size, 0.1)
        put(s, at, noise(0.12, 280, 1700) * np.exp(-clock(0.12) * 34), 0.8 * size, -0.2)
        put(s, at + 0.01, ring(0.09, [430, 777, 1390], [40, 50, 70], [1, 0.6, 0.4], 0.05), 0.25 * size, 0.4)
        at += gap
        gap *= 1.17
    # Two coughs of smoke.
    for start, size, long in ((0.5, 0.75, 0.2), (0.86, 1.0, 0.3)):
        t = clock(long)
        puff = sweep(noise(long, 150, 5000), 1300 * np.exp(-t * 5) + 330, 1.8)
        rasp = 0.6 + 0.4 * np.sign(tone(58 - 60 * t))
        put(s, start, puff * rasp * gate(t, 0.006, long * 0.7), 1.5 * size, 0.2)
    t = clock(0.62)
    wheeze = tone(430 * np.exp(-t * 1.5) * (1 + 0.03 * np.sin(TAU * 9 * t)))
    wheeze += 0.5 * tone(860 * np.exp(-t * 1.5) * (1 + 0.03 * np.sin(TAU * 9 * t)))
    put(s, 1.0, (0.4 * wheeze + 0.9 * sweep(noise(0.62, 300, 5000), 1500 * np.exp(-t * 2), 3)) * gate(t, 0.05, 0.4), 0.5, -0.2)
    for i, when in enumerate((1.5, 1.64, 1.72, 1.77)):
        put(s, when, rocket_lands(1.15 + 0.04 * i), 0.55 * 0.65 ** i, 0.5)
    return warm(room(s, 0.45, 0.14, 250, 4000), 1.4)


# The core and the golden toilet
def gulp_out(low):
    """Something round squeezes through a hole: a cork pop with a glassy ping."""
    s = blank(1.0)
    t = clock(0.16)
    pitch = low * (1 + 2.6 * (1 - np.exp(-t * 26)))
    put(s, 0, (tone(pitch) + 0.5 * tone(pitch * 2)) * np.exp(-t * 20), 1.3)
    put(s, 0, slide(0.25, 380, 90, 30, 14), 0.9)
    put(s, 0, tap(0.03, 700, 8000, 130), 0.9)
    put(s, 0.01, bell(84, 0.9), 0.4)
    put(s, 0.05, bell(91, 0.9), 0.3)
    return s


def core_dropped():
    """It pops out of the hatch, whistles as it falls, and the ship catches it with a deep clang."""
    s = blank(2.1, stereo=True)
    put(s, 0, gulp_out(150), 0.85)
    t = clock(0.74)
    along = t / t[-1]
    f = 2093 * (0.19 ** (along ** 1.25)) * (1 + 0.012 * np.sin(TAU * 7 * t))
    whistle = tone(f) + 0.22 * tone(f * 2) + 0.1 * tone(f * 3)
    whistle += 0.5 * sweep(noise(0.74, 300, 7000), f, 9)
    turn = np.sin(TAU * 1.3 * t) * 0.5
    shaped = whistle * gate(t, 0.03, 0.03) * (0.55 + 0.45 * along)
    put(s, 0, np.stack([shaped * np.sqrt(1 - turn), shaped * np.sqrt(1 + turn)], axis=1), 0.36)
    land = 0.76
    put(s, land, warm(slide(0.8, 260, 62, 22, 6.5), 2.4), 1.25)
    put(s, land, tap(0.05, 300, 5000, 80), 1.0)
    put(s, land, ring(1.2, [131, 262, 393, 641, 1046, 1570, 2210], [5, 5, 6, 8, 9, 12, 16],
                      [0.4, 0.5, 0.4, 0.3, 0.25, 0.15, 0.1], 0.01), 0.7)
    put(s, land + 0.13, helmet_lands(0.85), 0.35, 0.3)
    # Safe: a soft glassy C chord blooms out of the clang.
    for i, note in enumerate((72, 79, 84, 88)):
        put(s, land + 0.06 + 0.05 * i, bell(note, 1.2, 0.8), 0.3, 0.6 * (-1) ** i)
    return room(s, 0.8, 0.2, 250, 5000)


def toilet_beamed():
    """A wobbling beam lifts it away, then a cheeky toy ta-da."""
    s = blank(2.9, stereo=True)
    put(s, 0, gulp_out(230), 0.55)
    t = clock(1.05)
    along = t / t[-1]
    f = 330 * 2 ** (1.75 * along ** 1.3) * (1 + 0.035 * np.sin(TAU * (6 * t + 4 * t * t)))
    beam = sum(tone(f * k + off) / k for k in (1, 2, 3) for off in (-3, 3))
    beam = beam * (0.7 + 0.3 * np.sin(TAU * 23 * t)) * gate(t, 0.06, 0.12)
    turn = np.sin(TAU * 2.2 * t) * 0.7
    put(s, 0, np.stack([beam * np.sqrt(1 - turn), beam * np.sqrt(1 + turn)], axis=1), 0.17)
    put(s, 0, sweep(noise(1.05, 400, 9000), 700 + 4200 * along ** 1.5, 5) * gate(t, 0.1, 0.1), 0.45, 0.2)
    for i in range(30):
        at = 0.04 + 0.98 * i / 30
        put(s, at, bell(scale((i * 3) % 8 + i // 5, 84), 0.5), 0.17, dice.uniform(-1, 1))
    ta_da(s, 1.12, 0.62)
    put(s, 1.32, bin_lid(1.2), 0.22, 0.4)
    for i, note in enumerate((84, 88, 91, 96, 100, 108)):
        put(s, 1.34 + 0.045 * i, bell(note, 1.1), 0.36, 0.8 * (-1) ** i)
    return warm(room(s, 0.9, 0.2, 400, 6000), 1.2)


def toilet_flushed():
    """A full flush: the rush, the swirl going down, three glugs and a burp."""
    s = blank(2.5, stereo=True)
    t = clock(1.5)
    along = t / t[-1]
    swirl = np.sin(TAU * (2.2 * t + 2.6 * t * t))
    rush = noise(1.5, 180, 8000)
    level = gate(t, 0.07, 0.35) * (0.75 + 0.25 * swirl)
    for side, lean in ((-0.8, 1), (0.8, -1)):
        water = sweep(rush, (1900 * (1 - along) ** 1.2 + 380) * (1 + 0.4 * lean * swirl), 2.0)
        water += 0.7 * sweep(noise(1.5, 200, 3000), 460 * (1 + 0.35 * swirl), 4)
        put(s, 0.03, water * level, 0.95, side)
    put(s, 0, ring(0.4, [418, 655, 1184, 1873], [16, 18, 23, 28], [1, 1, 0.7, 0.4]), 0.55)
    put(s, 0, slide(0.2, 260, 120, 30, 20), 0.8)
    for at, low, long, size in ((1.12, 210, 0.13, 0.9), (1.36, 180, 0.15, 1.1), (1.63, 150, 0.19, 1.3)):
        b = clock(long)
        rise = low + low * 2.1 * (b / long) ** 2.2
        bubble = (tone(rise) + 0.5 * tone(rise * 2) + 0.25 * tone(rise * 3.1)) * gate(b, 0.015, 0.05)
        put(s, at, bubble, size, dice.uniform(-0.3, 0.3))
    b = clock(0.34)
    burp = sum(tone((96 - 60 * b) * k) / k ** 0.6 for k in range(1, 14))
    burp = sweep(burp, 420 + 500 * np.sin(np.pi * b / 0.34), 3.5) * gate(b, 0.03, 0.16)
    put(s, 1.95, burp, 0.42)
    return warm(room(s, 0.45, 0.14, 300, 4500), 1.3)


# Buttons
def ui_tap():
    """A chunky toy button: a wooden click with a bubble in it."""
    s = blank(0.22)
    t = clock(0.07)
    put(s, 0, tone(430 + 520 * (t / 0.07) ** 0.6) * np.exp(-t * 42), 1.0)
    put(s, 0, ring(0.12, [880, 1410, 2350, 3700], [50, 55, 70, 90], [0.5, 0.4, 0.3, 0.2]), 0.9)
    put(s, 0, tap(0.006, 1500, 8000, 600), 0.6)
    return room(s, 0.15, 0.08, 500, 5000)


def ui_back():
    """The same button going down instead of up."""
    s = blank(0.24)
    t = clock(0.09)
    put(s, 0, tone(330 + 420 * np.exp(-t * 40)) * np.exp(-t * 32), 1.0)
    put(s, 0, ring(0.12, [587, 940, 1570, 2500], [45, 50, 65, 85], [0.6, 0.4, 0.3, 0.2]), 0.9)
    put(s, 0, tap(0.006, 1200, 6000, 600), 0.6)
    return room(s, 0.15, 0.08, 400, 4000)


def whoosh():
    """Something big slides past from left to right."""
    long = 0.62
    t = clock(long)
    along = t / long
    shape = np.sin(np.pi * along ** 0.75) ** 2
    pitch = 380 + 2300 * np.sin(np.pi * along ** 0.85) ** 1.5
    s = blank(long, stereo=True)
    for side, lean in ((-0.9, 1 - along), (0.9, along)):
        air = sweep(noise(long, 150, 9000), pitch, 1.5) + 0.4 * sweep(noise(long, 150, 4000), pitch * 0.45, 3)
        put(s, 0, air * shape * (0.35 + 0.65 * lean), 1, side)
    return room(s, 0.35, 0.12, 400, 5000)
