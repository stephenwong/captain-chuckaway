"""What each kind of junk sounds like when it lands and when it implodes."""

import numpy as np

from kit import (TAU, blank, clock, dice, gate, noise, pluck, put, ring, room, slide, sweep, tone,
                 warm)


def tap(seconds, low, high, fade):
    """The short scratchy click of two things touching."""
    return noise(seconds, low, high) * np.exp(-clock(seconds) * fade)


# Landings. V nudges the pitch, so no two are the same.
def crate_lands(v):
    """A wooden knock: the plank rings briefly over the hollow box behind it."""
    s = ring(0.34, np.array([212, 338, 512, 803, 1270, 1985]) * v, [26, 24, 34, 46, 66, 95],
             [0.7, 1, 0.75, 0.55, 0.4, 0.22], wander=0.04)
    put(s, 0, slide(0.12, 330 * v, 150 * v, 45, 32), 0.7)
    put(s, 0, tap(0.03, 700, 5200, 190), 0.8)
    # A lighter second corner comes down just after the first.
    again = 0.055 + 0.03 * v
    put(s, again, ring(0.16, np.array([395, 640, 1010]) * v, [36, 48, 70], [1, 0.7, 0.4], 0.04), 0.3)
    return room(warm(s, 1.4), 0.22, 0.14, 200, 3000)


def toilet_lands(v):
    """A hollow china clunk: a thick bowl, so it is dull at the bottom and glassy on top."""
    s = ring(0.6, np.array([418, 655, 1184, 1873, 2790, 4120]) * v, [15, 17, 22, 27, 36, 55],
             [0.85, 1, 0.65, 0.5, 0.3, 0.16], wander=0.03)
    # Two pitches very close together give china its wobble.
    s += ring(0.6, np.array([663, 1199]) * v, [17, 23], [0.55, 0.3])
    put(s, 0, slide(0.14, 300 * v, 205 * v, 40, 24), 0.8)
    put(s, 0, tap(0.012, 2200, 9000, 420), 0.7)
    put(s, 0.09 + 0.03 * v, ring(0.2, np.array([1010, 1930, 2960]) * v, [38, 46, 60], [1, 0.6, 0.4]), 0.16)
    return room(s, 0.25, 0.12, 400, 5000)


def sofa_lands(v):
    """A soft thump, then the springs inside it wobble."""
    t = clock(0.62)
    s = 1.1 * slide(0.62, 230 * v, 98, 26, 15)
    s += 0.75 * noise(0.62, 160, 950) * np.exp(-t * 32)
    turn = 330 * v * (1 + 0.16 * np.sin(TAU * 15 * t) * np.exp(-t * 5))
    spring = tone(turn) + 0.55 * tone(turn * 2.02) + 0.35 * tone(turn * 3.05)
    s += 0.34 * spring * np.exp(-t * 7.5) * np.minimum(1, t / 0.025)
    put(s, 0.012, pluck(0.5, 247 * v, 0.6, 0.985), 0.35)
    return room(warm(s, 1.5), 0.2, 0.1, 200, 2400)


def helmet_lands(v):
    """A rubbery bonk that bounces once more."""
    s = blank(0.55)
    for at, size, lift in ((0, 1, 1), (0.17, 0.34, 1.12), (0.27, 0.13, 1.2)):
        pitch = lift * v
        t = clock(0.22)
        turn = 235 * pitch + 330 * pitch * np.exp(-t * 42)
        bonk = (tone(turn) + 0.5 * tone(turn * 2.4) + 0.22 * tone(turn * 4.3)) * np.exp(-t * 19)
        put(bonk, 0, tap(0.018, 900, 5000, 240), 0.55)
        put(bonk, 0, ring(0.22, np.array([905, 1480]) * pitch, [30, 42], [0.3, 0.18]))
        put(s, at, bonk, size)
    return room(warm(s, 1.6), 0.2, 0.1, 300, 3500)


def rocket_lands(v):
    """A light metal tock, like an empty can."""
    s = ring(0.42, np.array([612, 934, 1518, 2367, 3390, 4875]) * v, [30, 26, 27, 32, 40, 58],
             [0.55, 1, 0.7, 0.5, 0.36, 0.2], wander=0.04)
    s += ring(0.42, np.array([946, 2391]) * v, [25, 31], [0.4, 0.25])
    put(s, 0, tap(0.008, 2500, 10000, 520), 0.9)
    put(s, 0, slide(0.09, 420 * v, 260 * v, 50, 42), 0.6)
    for i in range(3):
        put(s, 0.05 + 0.035 * i + dice.uniform(0, 0.012), ring(0.08, np.array([1710, 2890, 4400]) * v,
            [70, 80, 100], [1, 0.6, 0.4], 0.05), 0.17 - 0.04 * i)
    return room(s, 0.25, 0.13, 600, 6000)


LANDINGS = {
    "crate": crate_lands, "toilet": toilet_lands, "sofa": sofa_lands,
    "helmet": helmet_lands, "rocket": rocket_lands,
}


# Implosions. Each is laid over the boom, and starts with the hit itself.
def splinter(v):
    """One plank snapping."""
    s = noise(0.07, 900 * v, 5200 * v) * np.exp(-clock(0.07) * 75)
    s += 0.8 * ring(0.07, np.array([540, 1130, 1790, 2650]) * v, [48, 55, 70, 90], [1, 0.8, 0.6, 0.4], 0.08)
    return s


def crate_implodes(v):
    """Planks splinter: one big crack, a rush of small ones, and a creak as the last gives way."""
    s = blank(0.95, stereo=True)
    put(s, 0, splinter(0.62 * v), 1.5)
    put(s, 0.004, crate_lands(0.8 * v), 0.9)
    at = 0.02
    while at < 0.62:
        size = np.exp(-at * 3.6) * dice.uniform(0.35, 1.05)
        put(s, at, splinter(dice.uniform(0.75, 1.7) * v), size, dice.uniform(-0.8, 0.8))
        at += dice.uniform(0.35, 1.65) * (0.013 + at * 0.045)
    # Wood creaks because it slips and sticks many times a second.
    t = clock(0.3)
    rate = 95 * v * (1 + 1.3 * t)
    creak = np.maximum(0, tone(rate)) ** 9 * (tone(rate * 7) + 0.6 * tone(rate * 13.2))
    put(s, 0.09, creak * gate(t, 0.03, 0.12), 0.32, 0.3)
    return room(warm(s, 1.5), 0.35, 0.14, 300, 4500)


def toilet_implodes(v):
    """China shatters over a flush that is cut short with a gulp."""
    s = blank(1.0, stereo=True)
    put(s, 0, toilet_lands(0.82 * v), 1.1)
    put(s, 0, tap(0.03, 1800, 10000, 130), 0.9)
    at = 0.012
    while at < 0.5:
        p = dice.uniform(1150, 5200) * v
        shard = ring(0.2, [p, p * 1.51, p * 2.27], [dice.uniform(24, 46), 48, 66], [1, 0.6, 0.35])
        put(s, at, shard, 0.42 * np.exp(-at * 4.5) * dice.uniform(0.3, 1), dice.uniform(-0.9, 0.9))
        at += dice.uniform(0.35, 1.65) * (0.011 + at * 0.06)
    t = clock(0.52)
    swirl = 1 + 0.38 * np.sin(TAU * (6 * t + 9 * t * t))
    rush = noise(0.52, 250, 6000)
    water = sweep(rush, (1500 - 1050 * t / t[-1]) * swirl * v, 2.6) + 0.5 * sweep(rush, 520 * swirl, 4)
    put(s, 0.07, water * gate(t, 0.09, 0.02) * (0.6 + 0.4 * swirl), 2.1)
    # The gulp: a bubble whose pitch jumps up as it closes.
    t = clock(0.13)
    gulp = tone(260 * v + 640 * (t / t[-1]) ** 2.4) * gate(t, 0.012, 0.035)
    put(s, 0.6, gulp + 0.4 * tone(520 * v + 1280 * (t / t[-1]) ** 2.4) * gate(t, 0.012, 0.05), 1.05)
    return room(s, 0.35, 0.12, 400, 5000)


def sofa_implodes(v):
    """A dog-toy squeak, then one long springy boing."""
    s = blank(1.35, stereo=True)
    put(s, 0, sofa_lands(0.8 * v), 0.9)
    t = clock(0.17)
    squeak = (780 + 620 * np.sin(np.pi * t / t[-1]) ** 0.7) * v
    voice = tone(squeak) + 0.55 * tone(squeak * 2) + 0.35 * tone(squeak * 3) + 0.2 * tone(squeak * 4)
    voice *= 1 + 0.35 * np.sin(TAU * 88 * t)
    put(s, 0.02, voice * gate(t, 0.012, 0.05), 0.34, -0.2)
    t = clock(1.15)
    # The wobble speeds up as it dies, like a ruler twanged on a table edge.
    wobble = np.sin(TAU * (7.5 * t + 5.5 * t * t))
    pitch = v * (205 + 150 * np.exp(-t * 3.2)) * (1 + 0.3 * wobble * np.exp(-t * 1.9))
    boing = sum(tone(pitch * k * (1 + 0.004 * k)) / k ** 0.9 for k in range(1, 8))
    boing *= (1 + 0.45 * wobble) * np.exp(-t * 3.3) * np.minimum(1, t / 0.008)
    put(s, 0.1, warm(boing / 3, 1.6), 0.95, 0.15)
    put(s, 0.1, pluck(1.1, 196 * v, 0.7, 0.995), 0.4, 0.5)
    put(s, 0.1, pluck(1.1, 294 * v, 0.7, 0.994), 0.25, -0.5)
    return room(s, 0.4, 0.13, 250, 4000)


def helmet_implodes(v):
    """A cork pop, with a puff of air and the glass visor ringing."""
    s = blank(0.75, stereo=True)
    t = clock(0.09)
    pop = tone((250 + 1050 * (1 - np.exp(-t * 34))) * v) * np.exp(-t * 34)
    pop += 0.4 * tone((500 + 2100 * (1 - np.exp(-t * 34))) * v) * np.exp(-t * 46)
    put(s, 0, pop, 1.8)
    put(s, 0, tap(0.02, 1200, 9000, 210), 1.0)
    put(s, 0.006, noise(0.26, 900, 5200) * np.exp(-clock(0.26) * 17), 0.55, 0.3)
    put(s, 0.012, ring(0.6, np.array([1046, 1580, 2637, 3951]) * v, [11, 13, 17, 24], [0.7, 0.45, 0.4, 0.2]), 0.32, -0.35)
    put(s, 0.1, helmet_lands(1.25 * v), 0.4, 0.4)
    # Two smaller pops chase the first.
    put(s, 0.075, pop, 0.65, -0.6)
    put(s, 0.135, pop, 0.4, 0.6)
    return room(warm(s, 1.4), 0.35, 0.13, 400, 5500)


def rocket_implodes(v):
    """Loose bolts rattle faster and faster, then it whooshes off."""
    s = blank(1.0, stereo=True)
    put(s, 0, rocket_lands(0.75 * v), 1.0)
    at, gap, side = 0.03, 0.05, 1
    while at < 0.38:
        p = dice.uniform(0.85, 1.25) * v
        put(s, at, ring(0.07, np.array([1240, 2110, 3380, 4900]) * p, [62, 70, 85, 100], [1, 0.8, 0.5, 0.3], 0.05),
            0.5 * (0.6 + at), 0.6 * side)
        put(s, at, tap(0.006, 2500, 9000, 500), 0.35, 0.6 * side)
        gap, side = max(0.017, gap * 0.9), -side
        at += gap * dice.uniform(0.85, 1.15)
    t = clock(0.8)
    along = t / t[-1]
    shape = np.minimum(1, along / 0.3) ** 1.6 * np.maximum(0, 1 - along) ** 1.3
    air = sweep(noise(0.8, 200, 9000), (420 + 2900 * along ** 1.5) * v, 1.7)
    jet = sum(tone((170 + 420 * along ** 1.4) * k * v) / k for k in range(1, 7))
    whoosh = (4.0 * air + 0.4 * jet) * shape
    put(s, 0.12, np.stack([whoosh * (1 - 0.6 * along), whoosh * (0.4 + 0.6 * along)], axis=1))
    return room(s, 0.35, 0.13, 400, 6000)


IMPLODES = {
    "crate": crate_implodes, "toilet": toilet_implodes, "sofa": sofa_implodes,
    "helmet": helmet_implodes, "rocket": rocket_implodes,
}
