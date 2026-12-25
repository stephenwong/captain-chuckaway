"""The recording desk: places notes in time, balances the band, adds a room and makes it loud enough.

Time runs in a circle. Anything that rings past the end carries on at the start, and the room,
tone and loudness steps also work in a circle, so a loop has no join to hear.
"""

import re
from functools import lru_cache

import numpy as np
from scipy import fft, ndimage, signal

from instruments import RATE

NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
KINDS = {
    "": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10), "maj7": (0, 4, 7, 11),
    "6": (0, 4, 7, 9), "m6": (0, 3, 7, 9), "o": (0, 3, 6, 9), "m7b5": (0, 3, 6, 10), "7b9": (0, 4, 7, 10, 13),
    "m9": (0, 3, 7, 10, 14), "9": (0, 4, 7, 10, 14), "maj9": (0, 4, 7, 11, 14), "7b13": (0, 4, 10, 8),
}


def number(name):
    """C4 is 60."""
    letter, sharp, octave = re.fullmatch(r"([A-G])([#b]?)(-?\d)", name).groups()
    return 12 * (int(octave) + 1) + NAMES[letter] + {"#": 1, "b": -1, "": 0}[sharp]


def chord(name):
    """The root and the notes of a chord, counted from 0 to 11."""
    letter, sharp, kind = re.fullmatch(r"([A-G])([#b]?)([^/]*)", name).groups()
    root = (NAMES[letter] + {"#": 1, "b": -1, "": 0}[sharp]) % 12
    return root, tuple((root + step) % 12 for step in KINDS[kind])


def read_line(text):
    """Turns "G4/.5 C5/.5 | -/4" into (beat, beats, note) for each note, and checks that every bar is full."""
    notes, start = [], 0.0
    for bar, part in enumerate(text.split("|")):
        beat = 0.0
        for word in part.split():
            name, beats = word.split("/")
            if name != "-":
                notes.append((start + beat, float(beats), number(name)))
            beat += float(beats)
        if abs(beat - 4) > 1e-6:
            raise ValueError(f"bar {bar + 1} has {beat} beats: {part}")
        start += 4
    return notes


class Song:
    def __init__(self, beats_a_minute, bars, chords, swing=0.5, seed=1, seconds=None):
        self.bars = bars
        self.swing = swing
        # A length that divides neatly is far quicker to work on, and changes the speed by less than anyone could hear.
        self.total = fft.next_fast_len(int((seconds or bars * 240 / beats_a_minute) * RATE), real=True)
        self.beat = 60 / beats_a_minute if seconds else self.total / RATE / bars / 4
        self.stems = {}
        self.notes = []  # For the checks: (stem, start beat, beats, note).
        self.dice = np.random.default_rng(seed)
        self.chords = [half for bar in chords.split("|") for half in self._halves(bar)]

    @staticmethod
    def _halves(bar):
        names = bar.split()
        return names * 2 if len(names) == 1 else names

    def chord_at(self, beat):
        return self.chords[int(beat // 2) % len(self.chords)]

    def seconds(self, beat):
        """Swing leans the off beats later."""
        whole = np.floor(beat)
        part = beat - whole
        part = part * 2 * self.swing if part < 0.5 else self.swing + (part - 0.5) * 2 * (1 - self.swing)
        return (whole + part) * self.beat

    def add(self, stem, sound, beat, size=1.0, side=0.0, loose=0.004, late=0.0):
        """Plays one sound. side runs from -1 (left) to 1 (right)."""
        when = self.seconds(beat) + late + self.dice.normal(0, loose)
        spots = (int(when * RATE) + np.arange(len(sound))) % self.total
        track = self.stems.setdefault(stem, np.zeros((self.total, 2), np.float32))
        angle = (side + 1) * np.pi / 4
        size = size * (1 + self.dice.normal(0, 0.05))
        np.add.at(track[:, 0], spots, sound * size * np.cos(angle))
        np.add.at(track[:, 1], spots, sound * size * np.sin(angle))

    def note(self, stem, beat, beats, pitch):
        self.notes.append((stem, beat, beats, pitch))

    def length(self, beat, beats):
        return self.seconds(beat + beats) - self.seconds(beat)

    def take(self, choices=3):
        return int(self.dice.integers(choices))

    def voicing(self, name, middle, count=3):
        """The notes of a chord that sit closest to a middle note, so the hands hardly move."""
        root, tones = chord(name)
        if len(tones) > count:  # The root is in the bass, and the fifth says least.
            fifth = (root + 7) % 12
            tones = [p for p in tones if p != fifth or len(tones) <= count]
            if len(tones) > count:
                tones = [p for p in tones if p != root]
            tones = tones[:count] if len(tones) > count else tones
        near = [min((p + 12 * o for o in range(2, 9)), key=lambda n: abs(n - middle)) for p in tones]
        return sorted(near)


# ---------------------------------------------------------------- the desk


@lru_cache(64)
def tone(total, steps):
    """How much each pitch is turned up. steps: (kind, pitch, sharpness, decibels)."""
    pitch = np.fft.rfftfreq(total, 1 / RATE)
    turn = np.exp(-2j * np.pi * pitch / RATE)
    result = np.ones(len(pitch), complex)
    for kind, middle, sharp, gain in steps:
        a = 10 ** (gain / 40)
        w = 2 * np.pi * middle / RATE
        alpha, c = np.sin(w) / (2 * sharp), np.cos(w)
        if kind == "bell":
            b0, b1, b2 = 1 + alpha * a, -2 * c, 1 - alpha * a
            a0, a1, a2 = 1 + alpha / a, -2 * c, 1 - alpha / a
        elif kind == "cut low":
            b0, b1, b2 = (1 + c) / 2, -(1 + c), (1 + c) / 2
            a0, a1, a2 = 1 + alpha, -2 * c, 1 - alpha
        elif kind == "cut high":
            b0, b1, b2 = (1 - c) / 2, 1 - c, (1 - c) / 2
            a0, a1, a2 = 1 + alpha, -2 * c, 1 - alpha
        else:
            side = 1 if kind == "high shelf" else -1
            r = 2 * np.sqrt(a) * alpha
            b0 = a * ((a + 1) + side * (a - 1) * c + r)
            b1 = -2 * side * a * ((a - 1) + side * (a + 1) * c)
            b2 = a * ((a + 1) + side * (a - 1) * c - r)
            a0 = (a + 1) - side * (a - 1) * c + r
            a1 = 2 * side * ((a - 1) - side * (a + 1) * c)
            a2 = (a + 1) - side * (a - 1) * c - r
        result *= (b0 + b1 * turn + b2 * turn ** 2) / (a0 + a1 * turn + a2 * turn ** 2)
    return result.astype(np.complex64)[:, None]


def shape(track, steps):
    if not steps:
        return track
    curve = tone(len(track), tuple(steps))
    return fft.irfft(fft.rfft(track.astype(np.float32), axis=0) * curve, len(track), axis=0)


def room(track, size=1.0, seed=5):
    """A small tin shed: a few quick echoes, then a soft tail that loses its brightness first."""
    dice = np.random.default_rng(seed)
    count = int(1.5 * size * RATE)
    t = np.arange(count) / RATE
    tail = np.zeros((count, 2))
    middle = dice.standard_normal(count)
    for ear in range(2):
        hiss = 0.55 * middle + 0.85 * dice.standard_normal(count)
        for low, high, last in ((180, 600, 0.95), (600, 2200, 0.85), (2200, 7500, 0.45)):
            b, a = signal.butter(2, (low, high), "band", fs=RATE)
            tail[:, ear] += signal.lfilter(b, a, hiss) * np.exp(-6.9 * t / (last * size))
        tail[:, ear] *= np.clip((t - 0.012) / 0.02, 0, 1)
        for _ in range(7):
            spot = int(dice.uniform(0.007, 0.055) * RATE)
            tail[spot, ear] += dice.choice((-1, 1)) * dice.uniform(1.5, 4) * np.exp(-spot / RATE * 25)
    tail /= np.sqrt(np.sum(tail ** 2, axis=0))
    total = len(track)
    padded = np.zeros((total, 2))
    padded[: min(count, total)] = tail[:total]
    return fft.irfft(fft.rfft(track, axis=0) * fft.rfft(padded.astype(np.float32), axis=0), total, axis=0)


def weigh(track):
    """The way ears judge loudness (ITU BS.1770): the power in each 0.4 second window."""
    pitch_curve = [("high shelf", 1681.97, 0.7072, 4.0), ("cut low", 38.135, 0.5003, 0)]
    power = np.sum(shape(track, pitch_curve).astype(float) ** 2, axis=1)
    size, hop = int(0.4 * RATE), int(0.1 * RATE)
    if len(power) < size:
        return np.array([power.mean()])
    sums = np.concatenate([[0], np.cumsum(np.concatenate([power, power[:size]]))])
    starts = np.arange(0, len(power), hop)
    return (sums[starts + size] - sums[starts]) / size


def loudness(track):
    """Loudness in LUFS, skipping the gaps."""
    blocks = weigh(track)
    scale = lambda p: -0.691 + 10 * np.log10(np.maximum(p, 1e-12))
    kept = blocks[scale(blocks) > -70]
    if not len(kept):
        return -99.0
    kept = kept[scale(kept) > scale(kept.mean()) - 10]
    return float(scale(kept.mean()))


def true_peak(track):
    """The loudest point between samples too, in decibels."""
    more = signal.resample_poly(np.vstack([track, track[:64]]), 4, 1, axis=0)
    return float(20 * np.log10(np.abs(more).max() + 1e-12))


def squeeze(track, over=-16.0, ratio=2.0, attack=0.02, release=0.20):
    """Gently holds back the loud moments, so the band sounds glued together."""
    power = np.sum(shape(track, [("cut low", 120, 0.7, 0)]) ** 2, axis=1)
    hop = 64
    short = np.array([part.mean() for part in np.array_split(power, len(power) // hop)])
    loud = 10 * np.log10(np.tile(short, 2) + 1e-9)
    wanted = np.maximum(0, loud - over) * (1 - 1 / ratio)
    held, now = np.zeros_like(wanted), 0.0
    up, down = np.exp(-hop / RATE / attack), np.exp(-hop / RATE / release)
    for i, w in enumerate(wanted):
        now = w + (now - w) * (up if w > now else down)
        held[i] = now
    held = held[len(short):]
    x = np.linspace(0, len(track), len(held), endpoint=False)
    curve = np.interp(np.arange(len(track)), x, held, period=len(track))
    return track * 10 ** (-curve / 20)[:, None], held


def limit(track, top=-2.0, ahead=0.004):
    """Turns single sharp peaks down just before they arrive."""
    ceiling = 10 ** (top / 20)
    count = len(track)
    peaks = np.abs(track).max(axis=1)
    fine = signal.resample_poly(np.vstack([track[-64:], track, track[:64]]), 4, 1, axis=0)[256:256 + 4 * count]
    peaks = np.maximum(peaks, np.abs(fine).max(axis=1).reshape(count, 4).max(axis=1))
    need = np.minimum(1, ceiling / np.maximum(peaks, 1e-9))
    size = int(ahead * RATE) | 1
    need = ndimage.minimum_filter1d(need, 2 * size + 1, mode="wrap")
    window = np.hanning(2 * size + 1)
    curve = ndimage.convolve1d(need, window / window.sum(), mode="wrap")
    return track * curve[:, None], curve


def widen(track, more=1.45):
    """Spreads the band out for headphones. What both ears share stays put, so one small speaker loses nothing."""
    middle, side = track.mean(axis=1, keepdims=True), (track[:, :1] - track[:, 1:]) / 2
    side = shape(side, [("cut low", 200, 0.7, 0)]) * more
    return np.hstack([middle + side, middle - side])


def mix(song, desk, loud=-15.0, size=1.0, wet=1.0):
    """desk: for each stem, (loudness against the others, room amount, tone steps)."""
    dry = np.zeros((song.total, 2), np.float32)
    send = np.zeros((song.total, 2), np.float32)
    heard = {}
    for name, track in song.stems.items():
        target, amount, steps = desk[name]
        track = shape(track, steps)
        track = track * 10 ** ((target - loudness(track)) / 20)
        heard[name] = track
        dry += track
        send += track * amount
    send = shape(send, [("cut low", 250, 0.7, 0), ("cut high", 7000, 0.7, 0)])
    full = dry + wet * room(send, size)
    full = shape(full, [("cut low", 45, 0.7, 0), ("low shelf", 130, 0.7, 2.5), ("bell", 3000, 0.7, 0.8), ("high shelf", 8000, 0.7, 1.0)])
    full = widen(full)
    full *= 10 ** ((-16 - loudness(full)) / 20)
    full, held = squeeze(full, over=-15.0)
    full = np.tanh(full * 1.15) / 1.15
    for _ in range(3):
        full *= 10 ** ((loud - loudness(full)) / 20)
        full, curve = limit(full)
    print(f"  held back {held.mean():.1f} dB on average, {held.max():.1f} at most; limiter {20 * np.log10(curve.min()):.1f} dB at most")
    return full, heard
