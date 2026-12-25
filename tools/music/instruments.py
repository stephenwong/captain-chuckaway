"""The scrapyard band: every instrument, built from sums and noise. Nothing is recorded.

Each function returns one note as a list of samples. All notes come out about equally loud,
so the numbers in the songs mean the same thing for every instrument.
"""

from functools import lru_cache

import numpy as np
from scipy import fft, signal

RATE = 44100
TAU = 2 * np.pi
_dice = np.random.default_rng(20261225)


def hz(note):
    return 440.0 * 2 ** ((note - 69) / 12)


def clock(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def noise(count, low, high):
    """Hiss that only holds the tones between low and high, with soft edges."""
    size = fft.next_fast_len(count, real=True)
    spectrum = fft.rfft(_dice.standard_normal(size))
    pitch = np.maximum(fft.rfftfreq(size, 1 / RATE), 1)
    spectrum *= 1 / np.sqrt(1 + (low / pitch) ** 4) / np.sqrt(1 + (pitch / high) ** 4)
    sound = fft.irfft(spectrum, size)[:count]
    return sound / (np.std(sound) + 1e-9)


def level(sound, window=0.06):
    """Makes the loudest moment of a note the same for everyone."""
    size = max(8, min(len(sound), int(window * RATE)))
    power = signal.fftconvolve(sound ** 2, np.ones(size) / size)
    return sound / np.sqrt(power.max() + 1e-12)


def tame(sound, top=2.6):
    """Rounds off a spiky start, which would click on a small speaker."""
    return level(top * np.tanh(level(sound) / top))


def edges(sound, rise=0.002, fall=0.03):
    up, down = int(rise * RATE) + 1, int(fall * RATE) + 1
    sound = sound.copy()
    sound[:up] *= np.sin(np.linspace(0, np.pi / 2, up)) ** 2
    sound[-down:] *= np.cos(np.linspace(0, np.pi / 2, down)) ** 2
    return sound


def resonate(sound, pitch, sharpness):
    b, a = signal.iirpeak(min(pitch, RATE * 0.45), sharpness, RATE)
    return signal.lfilter(b, a, sound)


def smooth_noise(count, speed):
    """A slow random wander, used so nothing is held perfectly still."""
    steps = max(4, int(count / RATE * speed) + 4)
    return np.interp(np.linspace(0, steps - 1, count), np.arange(steps), _dice.standard_normal(steps))


# ---------------------------------------------------------------- strings


def string(note, seconds, ring, dull, pick, hiss, soft):
    """A plucked string: a short push that runs round and round a loop, losing a little each time.

    ring: seconds until the lowest tone is gone. dull: how fast the bright tones die, as in gut against steel.
    """
    pitch = hz(note)
    blur = max(0.12, 11.34 * dull / pitch)
    reach = int(np.ceil(3 * np.sqrt(blur)))
    smear = np.exp(-np.arange(-reach, reach + 1) ** 2 / (2 * blur))
    delay = RATE / pitch - reach
    whole = int(delay) - 1
    part = delay - whole
    spots = np.arange(4)
    taps = np.array([np.prod([(part - m) / (k - m) for m in spots if m != k]) for k in spots])
    taps = np.convolve(taps, smear / smear.sum())
    taps *= 10 ** (-3 / (pitch * ring))
    count = int(seconds * RATE)
    period = int(RATE / pitch)
    push = np.zeros(count)
    push[1] = 1.0
    push[: period] += hiss * _dice.standard_normal(period) / np.sqrt(period)
    push[int(pick * period) + 1] -= 1.0
    b, a = signal.butter(1, soft / (RATE / 2))
    push = signal.lfilter(b, a, push)
    # One trip round the string at a time, because each trip only needs the one before.
    lead = whole + len(taps)
    sound = np.concatenate([np.zeros(lead), push, np.zeros(whole)])
    for start in range(lead, lead + count, whole):
        for step, tap in enumerate(taps):
            sound[start: start + whole] += tap * sound[start - whole - step: start - step]
    return sound[lead: lead + count]


@lru_cache(None)
def bass(note, seconds, hard, take):
    """A plucked bass on a tea chest. The woody middle is what a phone speaker can play."""
    s = string(note, seconds + 0.12, 1.3, 55, 0.17, 0.5, 1100 + 1900 * hard)
    body = s + 0.9 * resonate(s, 210, 2.0) + 0.8 * resonate(s, 430, 2.5) + 0.5 * resonate(s, 820, 2.5)
    thumb = noise(int(0.05 * RATE), 150, 1300) * np.exp(-clock(0.05) * 90)
    body = level(body)
    body[: len(thumb)] += (0.25 + 0.25 * hard) * thumb[: len(body)]
    body = np.tanh(0.9 * body) + 0.05 * np.tanh(3 * body)
    t = np.arange(len(body)) / RATE
    body += 0.62 * np.sin(TAU * hz(note) * t) * np.exp(-t * 2.6) * np.minimum(1, t / 0.008)  # Warmth for headphones.
    return level(edges(body, 0.001, 0.09))


@lru_cache(None)
def uke(note, seconds, hard, take):
    """A small junk ukulele with a tin body."""
    bend = _dice.normal(0, 0.03)
    s = string(note + bend, seconds, 0.75, 16, 0.21, 1.2, 2500 + 4000 * hard)
    s = 0.7 * s + 0.9 * resonate(s, 390, 2.2) + 0.7 * resonate(s, 720, 3) + 0.5 * resonate(s, 1900, 2)
    return edges(tame(s), 0.001, 0.05)


@lru_cache(None)
def nylon(note, seconds, hard, take):
    """A softer guitar for the space lounge."""
    bend = _dice.normal(0, 0.02)
    s = string(note + bend, seconds, 1.7, 20, 0.27, 0.4, 1600 + 2600 * hard)
    s = s + 0.6 * resonate(s, 110, 2) + 0.7 * resonate(s, 240, 2.5) + 0.3 * resonate(s, 1100, 2)
    return edges(tame(s), 0.0015, 0.08)


# ---------------------------------------------------------------- things you hit


def ringing(seconds, pitches, fades, sizes):
    t = clock(seconds)
    total = np.zeros_like(t)
    for pitch, fade, size in zip(pitches, fades, sizes):
        if pitch < RATE * 0.45:
            total += size * np.sin(TAU * pitch * t + _dice.uniform(0, 0.6)) * np.exp(-t * fade)
    return total


def with_tap(sound, size, low, high, fade=350):
    """Adds the small knock of the stick landing."""
    tap = noise(int(0.03 * RATE), low, high) * np.exp(-clock(0.03) * fade)
    sound = sound.copy()
    count = min(len(tap), len(sound))
    sound[:count] += size * np.abs(sound).max() * tap[:count] * 0.4
    return sound


@lru_cache(None)
def pipe(note, hard, take):
    """A cut length of pipe. Found pipes are never quite in tune, so each hit is a hair off."""
    f = hz(note + _dice.normal(0, 0.035))
    wobble = 1 + _dice.normal(0, 0.002)
    s = ringing(0.9, [f, f * 1.003, f * 2.756 * wobble, f * 5.404, f * 8.93],
        [7, 8.5, 16, 34, 60], [1, 0.45, 0.32 + 0.25 * hard, 0.10 + 0.16 * hard, 0.05 * hard])
    return level(edges(with_tap(s, 0.35 + 0.3 * hard, 900, 5000), 0.0008, 0.1))


@lru_cache(None)
def log(note, hard, take):
    """A wooden bar over a tin can: warm, short and round."""
    f = hz(note + _dice.normal(0, 0.02))
    s = ringing(0.7, [f, f * 3.98, f * 9.4], [8.5, 22, 60], [1, 0.22 + 0.2 * hard, 0.09 * hard])
    return level(edges(with_tap(s, 0.3, 500, 2600), 0.0008, 0.1))


@lru_cache(None)
def glass(note, hard, take):
    """A bottle tapped with a spoon."""
    f = hz(note + _dice.normal(0, 0.03))
    s = ringing(0.8, [f, f * 2.32, f * 4.25, f * 6.63], [9, 15, 26, 44], [1, 0.4, 0.2 + 0.2 * hard, 0.1])
    return level(edges(with_tap(s, 0.35, 2500, 9000), 0.0006, 0.1))


@lru_cache(None)
def glock(note, hard, take):
    """Little steel bars, for sparkle."""
    f = hz(note)
    s = ringing(1.8, [f, f * 1.0015, f * 2.756, f * 5.404], [2.8, 3.4, 7, 15], [1, 0.4, 0.22, 0.1 + 0.1 * hard])
    return level(edges(with_tap(s, 0.15, 3000, 10000), 0.0006, 0.2))


@lru_cache(None)
def vibes(note, hard, take):
    """Soft metal bars with a slow shimmer, for the space lounge."""
    f = hz(note)
    s = ringing(2.6, [f, f * 1.001, f * 3.99, f * 9.9], [1.6, 1.8, 5, 14], [1, 0.5, 0.2, 0.05 * hard])
    s *= 1 + 0.28 * np.sin(TAU * 4.6 * clock(2.6) + _dice.uniform(0, 6))
    return level(edges(with_tap(s, 0.08, 500, 2500), 0.002, 0.3))


@lru_cache(None)
def toy_piano(note, hard, take):
    """Tin rods in a plastic box. A bit sour and very cute."""
    f = hz(note + _dice.normal(0, 0.03))
    s = ringing(1.5, [f, f * 1.004, f * 2.0, f * 2.92, f * 5.6, f * 8.1],
        [3.8, 4.6, 6, 9, 18, 30], [1, 0.5, 0.35, 0.4, 0.22, 0.1])
    clunk = ringing(0.12, [310, 640, 1130], [45, 60, 80], [0.5, 0.35, 0.25])
    s[: len(clunk)] += clunk * (0.6 + 0.4 * hard)
    return level(edges(with_tap(s, 0.3, 1500, 7000), 0.0006, 0.15))


@lru_cache(None)
def block(pitch, take):
    """A wood block: tock."""
    f = pitch * (1 + _dice.normal(0, 0.006))
    s = ringing(0.16, [f, f * 1.47, f * 2.71, f * 4.1], [38, 55, 70, 90], [1, 0.5, 0.35, 0.15])
    return level(edges(with_tap(s, 0.5, 900, 5000), 0.0005, 0.03))


@lru_cache(None)
def clank(take):
    """A bent bit of metal."""
    wobble = 1 + _dice.normal(0, 0.01)
    f = 587.3 * wobble
    s = ringing(0.35, [f, f * 2.11, f * 3.26, f * 4.75, f * 7.3], [16, 19, 24, 30, 42], [1, 0.7, 0.5, 0.4, 0.2])
    return level(edges(with_tap(s, 0.6, 1500, 8000), 0.0005, 0.05))


@lru_cache(None)
def stomp(take):
    """A boot on a wooden floor. The knock in the middle carries it on a phone."""
    t = clock(0.32)
    drop = 62 * t + (170 - 62) * (1 - np.exp(-38 * t)) / 38
    s = np.sin(TAU * drop) * np.exp(-t * 14)
    s += 0.45 * noise(len(t), 160, 700) * np.exp(-t * 42)
    s += 0.35 * ringing(0.32, [236, 402], [30, 38], [1, 0.6])
    return level(edges(s, 0.001, 0.05))


@lru_cache(None)
def clap(take):
    """Three people clapping, never quite together."""
    count = int(0.28 * RATE)
    s = np.zeros(count)
    t = clock(0.28)
    for _ in range(3):
        start = int(abs(_dice.normal(0.006, 0.006)) * RATE)
        middle = _dice.uniform(1000, 1700)
        hit = noise(count, middle * 0.75, middle * 2.2) * (np.exp(-t * 95) + 0.12 * np.exp(-t * 26))
        s[start:] += hit[: count - start] * _dice.uniform(0.7, 1)
    return level(edges(s, 0.0008, 0.06))


@lru_cache(None)
def lid(seconds, hard, take):
    """A brush on a bin lid."""
    t = clock(seconds)
    shape = np.minimum(1, t / (0.004 + 0.02 * (1 - hard))) * np.exp(-t * 4.8 / seconds)
    metal = sum(np.sin(TAU * f * t + p) for f, p in ((2130, 0), (3170, 1), (4390, 2), (5630, 3), (7310, 4)))
    s = (noise(len(t), 2600, 9500) + 0.10 * metal * np.exp(-t * 6)) * shape
    return level(edges(s, 0.001, seconds * 0.2))


@lru_cache(None)
def sweep(seconds, take):
    """The brush going round the lid, louder in the middle."""
    t = clock(seconds)
    shape = np.sin(np.pi * np.clip(t / seconds, 0, 1)) ** 1.5
    return level(noise(len(t), 1800, 7000) * shape * (1 + 0.15 * smooth_noise(len(t), 30)))


@lru_cache(None)
def crash(take):
    """The bin lid hit properly."""
    t = clock(2.2)
    s = noise(len(t), 1500, 9000) * (0.6 * np.exp(-t * 3.2) + np.exp(-t * 16))
    pitches = _dice.uniform(500, 7500, 34)
    s += 0.30 * ringing(2.2, pitches, 2.2 + pitches / 1800, _dice.uniform(0.3, 1, 34))
    return level(edges(s, 0.0008, 0.5))


@lru_cache(None)
def shaker(hard, take):
    """Screws in a tin."""
    t = clock(0.11)
    shape = np.exp(-((t - 0.028) / 0.02) ** 2) + 0.35 * np.exp(-((t - 0.06) / 0.02) ** 2)
    return level(edges(noise(len(t), 4200, 10500) * shape, 0.001, 0.02))


@lru_cache(None)
def sleigh(hard, take):
    """A strap of sleigh bells, all jingling a moment apart."""
    t = clock(0.5)
    s = np.zeros_like(t)
    for _ in range(26):
        f = _dice.choice([3950, 4430, 5010, 5630, 6320, 7090, 7900]) * _dice.uniform(0.985, 1.015)
        start = int(abs(_dice.normal(0.012, 0.014)) * RATE)
        ring = np.sin(TAU * f * t + _dice.uniform(0, 6)) * np.exp(-t * _dice.uniform(9, 20))
        s[start:] += ring[: len(t) - start] * _dice.uniform(0.4, 1)
    s += 0.8 * noise(len(t), 5000, 11000) * np.exp(-t * 45)
    return level(edges(s, 0.002, 0.1))


@lru_cache(None)
def boing(take):
    """A sofa spring having the last word."""
    t = clock(1.0)
    turn = 250 * t + 90 * t * t + (125 / (TAU * 9)) * (1 - np.cos(TAU * 9 * t)) * np.exp(-t * 1.6)
    s = (np.sin(TAU * turn) + 0.4 * np.sin(TAU * 2 * turn) + 0.2 * np.sin(TAU * 3 * turn)) * np.exp(-t * 3.6)
    return level(edges(s, 0.006, 0.2))


# ---------------------------------------------------------------- things you blow or squeeze

TABLE = 4096


@lru_cache(None)
def shape_of(kind, octave):
    """One turn of a wave for an instrument, without any tone too high to play."""
    base = 440 * 2 ** (octave / 3)
    count = max(1, int(10500 / base))
    k = np.arange(1, count + 1)
    f = k * base

    def bump(middle, width):
        return np.exp(-(np.log2(f / middle) / width) ** 2)

    if kind == "reed":
        size = k ** -0.75 * np.where(k % 2 == 1, 1, 0.75) / (1 + (f / 3400) ** 2.5) * (1 + 1.1 * bump(1500, 0.7))
    elif kind == "low reed":
        size = k ** -0.9 / (1 + (f / 1500) ** 2) * (1 + 0.8 * bump(700, 0.7))
    elif kind == "dark brass":
        size = k ** -1.3 / (1 + (f / 750) ** 3) * (1 + 1.0 * bump(380, 0.8))
    elif kind == "bright brass":
        size = k ** -0.45 / (1 + (f / 2300) ** 2.6) * (1 + 0.8 * bump(1100, 0.8))
    elif kind == "theremin":
        size = np.array([1, 0.32, 0.17, 0.07, 0.035, 0.015])[:count]
        k = k[:6]
    else:
        size = np.array([1, 0.05, 0.012])[:count]
        k = k[:3]
    turn = np.arange(TABLE) / TABLE
    wave = np.zeros(TABLE)
    for step, amount in zip(k, size):
        wave += amount * np.sin(TAU * step * turn + 0.7 * step * (kind in ("reed", "low reed")))
    return wave / np.sqrt(np.mean(wave ** 2))


def spin(pitch, kind):
    """Plays a wave at a pitch that may move all the time."""
    octave = int(np.ceil(3 * np.log2(np.max(pitch) / 440)))
    wave = shape_of(kind, octave)
    turn = np.cumsum(pitch) / RATE % 1 * TABLE
    spot = turn.astype(int)
    part = turn - spot
    return wave[spot % TABLE] * (1 - part) + wave[(spot + 1) % TABLE] * part


def bend(note, cents):
    return hz(note) * 2 ** (cents / 1200)


@lru_cache(None)
def squeezebox(note, seconds, hard, take, low=0.35):
    """An accordion found in a skip: three reeds a little apart, a sagging start and leaky bellows."""
    seconds += 0.05
    t = clock(seconds)
    sag = -38 * np.exp(-t * 26)
    shake = 5 * np.sin(TAU * 5.1 * t + _dice.uniform(0, 6)) * np.clip((t - 0.25) / 0.3, 0, 1)
    s = np.zeros_like(t)
    for off, size in ((-8, 0.42), (1, 1.0), (11, 0.42)):
        s += size * spin(bend(note, sag + shake + off + _dice.normal(0, 1)), "reed")
    s += low * 1.6 * spin(bend(note - 12, sag * 0.6 - 4), "reed")
    swell = 0.86 + 0.14 * np.sin(np.pi * np.clip(t / seconds, 0, 1)) + 0.03 * smooth_noise(len(t), 7)
    s = level(s) * swell
    s += 0.05 * noise(len(t), 1200, 5000) * (0.6 + np.exp(-t * 30))
    return level(edges(s, 0.030 - 0.016 * hard, 0.055))


@lru_cache(None)
def pad(note, seconds, take):
    """The same squeezebox played very quietly at the low end, for warmth behind the tune."""
    seconds += 0.12
    t = clock(seconds)
    s = sum(spin(bend(note, off + 3 * np.sin(TAU * 4.7 * t + off)), "low reed") for off in (-8, 7))
    s = s * (0.85 + 0.15 * np.sin(np.pi * t / seconds))
    return level(edges(s, 0.09, 0.14))


@lru_cache(None)
def horn(note, seconds, hard, take, scoop=60.0, kind=1.0, swell=0.0):
    """Dented brass. It gets brighter as it gets louder, like the real thing."""
    seconds += 0.04
    t = clock(seconds)
    drift = -scoop * np.exp(-t * 34) + 4 * smooth_noise(len(t), 6)
    drift += 9 * np.sin(TAU * 5.2 * t) * np.clip((t - 0.3) / 0.4, 0, 1)
    pitch = bend(note, drift)
    strength = np.minimum(1, t / 0.035) * (0.72 + 0.28 * np.exp(-t * 7))
    if swell:  # Hits hard, drops back, then grows and shakes until the cut.
        grow = np.clip(t / seconds, 0, 1)
        strength *= 1 - swell * np.exp(-((grow - 0.28) / 0.24) ** 2)
        drift += 28 * swell * np.sin(TAU * 6.1 * t) * np.clip((grow - 0.45) / 0.5, 0, 1)
        pitch = bend(note, drift)
    mix = np.clip((0.15 + 0.75 * hard) * kind * strength ** 2, 0, 1)
    s = spin(pitch, "dark brass") * (1 - mix) + spin(pitch, "bright brass") * mix * 0.8
    s += 0.07 * noise(len(t), 300, 2500) * np.exp(-t * 40)
    return level(edges(s * strength, 0.012, 0.05))


@lru_cache(None)
def bottle(note, seconds, take):
    """Someone blowing across a bottle."""
    seconds += 0.03
    t = clock(seconds)
    f = hz(note + _dice.normal(0, 0.03))
    pitch = f * 2 ** ((-45 * np.exp(-t * 30) + 6 * np.sin(TAU * 4.8 * t) * np.clip(t / 0.5, 0, 1)) / 1200)
    s = np.sin(TAU * np.cumsum(pitch) / RATE)
    s += 0.16 * np.sin(TAU * 3 * np.cumsum(pitch) / RATE) + 0.05 * np.sin(TAU * 2 * np.cumsum(pitch) / RATE)
    s += (0.09 + 0.40 * np.exp(-t * 34)) * noise(len(t), f * 0.85, f * 3.0)
    return level(edges(s, 0.022, 0.07))


def line(notes, kind):
    """A whole tune in one breath, so the pitch slides from note to note.

    notes: (start, length, pitch, strength) in seconds. kind is "whistle" or "theremin".
    """
    slide, rise, breath = (0.055, 0.028, 0.05) if kind == "whistle" else (0.17, 0.07, 0.006)
    count = int((notes[-1][0] + notes[-1][1] + 0.35) * RATE)
    pitch = np.full(count, float(notes[0][2]))
    loud = np.zeros(count)
    for i, (start, length, note, strength) in enumerate(notes):
        a, b = int(start * RATE), int((start + length) * RATE)
        early = a
        if i:
            gap = start - notes[i - 1][0] - notes[i - 1][1]
            early = int((start - max(0.0, gap) * 0.5) * RATE)
        pitch[early:] = note
        loud[a:b] = strength
        follows = i + 1 < len(notes) and notes[i + 1][0] - start - length < 0.02
        if follows:
            dip = int((0.022 if notes[i + 1][2] != note else 0.045) * RATE)
            loud[b - dip: b] *= 0.72 if notes[i + 1][2] != note else 0.15
    window = np.hanning(int(slide * RATE))
    window /= window.sum()
    wide = np.pad(pitch, len(window), mode="edge")
    pitch = signal.fftconvolve(wide, window, "same")[len(window): -len(window)]
    window = np.hanning(int(rise * 2 * RATE))
    loud = np.maximum(0, signal.fftconvolve(loud, window / window.sum(), "same"))
    # Shaking only comes in once a note is held, as a person would do it.
    held = np.zeros(count)
    for start, length, _, _ in notes:
        a, b = int(start * RATE), min(count, int((start + length) * RATE))
        held[a:b] = np.clip((np.arange(b - a) / RATE - 0.16) / 0.28, 0, 1)
    t = np.arange(count) / RATE
    speed = 5.6 if kind == "whistle" else 5.9
    wobble = np.sin(TAU * np.cumsum(speed + 0.35 * smooth_noise(count, 2)) / RATE)
    deep = 0.22 if kind == "whistle" else 0.42
    pitch = pitch + wobble * held * deep + 0.035 * smooth_noise(count, 5)
    steps = hz(pitch)
    s = spin(steps, kind) * (1 + 0.10 * wobble * held)
    air = noise(count, 1400, 6500)
    turn = TAU * np.cumsum(steps) / RATE
    close = noise(count, 20, 160) * np.sin(turn) + noise(count, 20, 160) * np.cos(turn)
    s = s + breath * air + breath * 1.5 * close
    return s * loud
