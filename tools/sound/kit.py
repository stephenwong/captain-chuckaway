"""The building blocks for every sound effect: ringing objects, noise, echoes and loudness."""

import wave

import numpy as np
from scipy.ndimage import maximum_filter1d, uniform_filter1d
from scipy.signal import butter, fftconvolve, lfilter, resample_poly, sosfiltfilt

RATE = 44100
TAU = 2 * np.pi
CEILING = 0.89  # Leaves a little headroom, so nothing ever clips.

dice = np.random.default_rng(1)


def seed(number):
    """Makes the random parts of a sound come out the same every time."""
    dice.bit_generator.state = np.random.default_rng(number).bit_generator.state


def clock(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def hz(note):
    """The pitch of a piano key number. 60 is middle C."""
    return 440.0 * 2 ** ((note - 69) / 12)


def noise(seconds, low, high):
    """Noise between two pitches, with soft edges. It also joins up with itself, so it can loop."""
    n = int(RATE * seconds)
    spec = np.fft.rfft(dice.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / RATE) + 1e-6
    out = np.fft.irfft(spec / np.sqrt((1 + (low / f) ** 4) * (1 + (f / high) ** 4)), n)
    return out / np.abs(out).max()


def let_go(seconds):
    """Fades the last part of a sound, so that it never stops with a click."""
    t = clock(seconds)
    return np.minimum(1, (t[-1] - t) / (0.2 * seconds)) ** 2


def ring(seconds, pitches, fades, sizes, wander=0.0):
    """An object that has been struck: each pitch dies away at its own speed."""
    t = clock(seconds)
    out = np.zeros_like(t)
    for p, d, s in zip(pitches, fades, sizes):
        p *= 1 + wander * dice.uniform(-1, 1)
        s *= 1 + 6 * wander * dice.uniform(-1, 1)
        out += s * np.sin(TAU * p * t) * np.exp(-t * d)
    return out * let_go(seconds)


def tone(pitch, phase=0.0):
    """A sine that follows a changing pitch."""
    return np.sin(TAU * np.cumsum(pitch) / RATE + phase)


def slide(seconds, high, low, speed, fade):
    """A tone that falls from high to low, like something heavy landing."""
    t = clock(seconds)
    return tone(low + (high - low) * np.exp(-speed * t)) * np.exp(-t * fade) * let_go(seconds)


def pluck(seconds, pitch, bright=0.5, hold=0.996):
    """A plucked wire (the Karplus-Strong trick: a click going round and round a delay)."""
    size = int(RATE / pitch - 0.5)
    click = np.zeros(int(RATE * seconds))
    click[:size] = dice.uniform(-1, 1, size)
    loop = np.zeros(size + 2)
    loop[0], loop[size], loop[size + 1] = 1, -hold * bright, -hold * (1 - bright)
    return lfilter([1.0], loop, click) * let_go(seconds)


def sweep(sound, pitch, narrow=2.0):
    """Lets through only the noise near a moving pitch, like wind in a pipe."""
    out = np.empty(len(sound))
    turn = 2 * np.sin(np.pi * np.minimum(pitch, RATE / 6.5) / RATE)
    low = band = 0.0
    damp = 1 / narrow
    for i, (x, f) in enumerate(zip(sound.tolist(), turn.tolist())):
        low += f * band
        band += f * (x - low - damp * band)
        out[i] = band
    return out


def cut(sound, low=None, high=None, order=2):
    """Removes everything below low and above high."""
    if low:
        sound = sosfiltfilt(butter(order, low, "high", fs=RATE, output="sos"), sound, axis=0)
    if high:
        sound = sosfiltfilt(butter(order, high, "low", fs=RATE, output="sos"), sound, axis=0)
    return sound


def warm(sound, drive):
    """Overdrives a sound, which adds the higher notes that a phone speaker can play."""
    up = np.tanh(drive * resample_poly(sound, 4, 1, axis=0))
    return resample_poly(up, 1, 4, axis=0) / np.tanh(drive)


def gate(t, attack, release):
    """Softens the start and the end of a held note."""
    return np.minimum(1, t / attack) * np.clip((t[-1] - t) / release, 0, 1)


def blank(seconds, stereo=False):
    n = int(RATE * seconds)
    return np.zeros((n, 2)) if stereo else np.zeros(n)


def put(track, at, sound, size=1.0, side=0.0):
    """Adds a sound to a track. Side runs from -1 for left to 1 for right."""
    i = int(at * RATE)
    n = min(len(sound), len(track) - i)
    if n <= 0:
        return
    if track.ndim == 1:
        track[i:i + n] += sound[:n] * size
    elif sound.ndim == 2:
        track[i:i + n] += sound[:n] * size
    else:
        track[i:i + n, 0] += sound[:n] * size * np.sqrt((1 - side) / 2) * 1.414
        track[i:i + n, 1] += sound[:n] * size * np.sqrt((1 + side) / 2) * 1.414


def room(sound, seconds=0.5, wet=0.15, low=250, high=3800, bounces=True):
    """The echo of a metal hold: a few early knocks off the walls, then a short tail."""
    n = int(RATE * seconds)
    fade = np.exp(-np.arange(n) / RATE * 6.5 / seconds)

    def echo(dry):
        tail = noise(seconds, low, high) * fade
        tail /= np.sqrt((tail ** 2).sum())
        if bounces:
            for at in dice.uniform(0.007, 0.045, 5):
                tail[int(at * RATE)] += dice.uniform(-0.35, 0.35)
        return dry + wet * fftconvolve(dry, tail)[:len(dry)]

    if sound.ndim == 1:
        return echo(sound)
    return np.stack([echo(sound[:, 0]), echo(sound[:, 1])], axis=1)


def loudness(sound, phone=True, window=0.2):
    """How loud the loudest fifth of a second seems, in decibels. Phone leaves out deep notes."""
    mono = sound if sound.ndim == 1 else sound.mean(axis=1)
    size = int(window * RATE)
    mono = np.concatenate([np.zeros(size), mono, np.zeros(size)])
    f = np.fft.rfftfreq(len(mono), 1 / RATE) + 1e-6
    ear = (12194 ** 2 * f ** 4) / ((f ** 2 + 20.6 ** 2) * np.sqrt((f ** 2 + 107.7 ** 2)
        * (f ** 2 + 737.9 ** 2)) * (f ** 2 + 12194 ** 2)) * 1.2589
    if phone:
        ear = ear / np.sqrt(1 + (350 / f) ** 6)
    heard = np.fft.irfft(np.fft.rfft(mono) * ear, len(mono))
    return 10 * np.log10(uniform_filter1d(heard ** 2, size).max() + 1e-12)


def limit(sound, ceiling=CEILING, reach=0.004):
    """Turns the sound down smoothly just before each peak, instead of clipping it."""
    size = int(reach * RATE) | 1
    level = np.abs(sound) if sound.ndim == 1 else np.abs(sound).max(axis=1)
    need = maximum_filter1d(level, 2 * size + 1)
    turn = uniform_filter1d(np.minimum(1, ceiling / np.maximum(need, 1e-9)), size)
    return sound * (turn if sound.ndim == 1 else turn[:, None])


def finish(sound, target=-16.0, is_loop=False, tail=0.03, most_cut=5.0):
    """Trims, softens the ends and sets the loudness. Limits by at most most_cut decibels."""
    if not is_loop:
        sound = cut(sound, low=30)
        level = np.abs(sound) if sound.ndim == 1 else np.abs(sound).max(axis=1)
        heard = np.nonzero(level > level.max() * 0.0012)[0]
        sound = sound[:min(len(sound), heard[-1] + int(tail * RATE))].copy()
        fade_in, fade_out = int(0.0006 * RATE), min(int(tail * RATE), len(sound) // 3)
        shape = np.ones(len(sound))
        shape[:fade_in] = np.linspace(0, 1, fade_in)
        shape[-fade_out:] = np.cos(np.linspace(0, np.pi / 2, fade_out)) ** 2
        sound = sound * (shape if sound.ndim == 1 else shape[:, None])
    gain = 10 ** ((target - loudness(sound)) / 20)
    room_left = CEILING / np.abs(sound).max() * 10 ** (most_cut / 20)
    sound = sound * min(gain, room_left)
    return sound if is_loop else limit(sound)


def save(path, sound):
    assert np.abs(sound).max() <= 0.98, path
    with wave.open(str(path), "wb") as out:
        out.setnchannels(1 if sound.ndim == 1 else 2)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(np.round(sound * 32767).astype("<i2").tobytes())


def read(path):
    with wave.open(str(path)) as file:
        data = np.frombuffer(file.readframes(file.getnframes()), "<i2") / 32768
        return data.reshape(-1, file.getnchannels()).squeeze(), file.getframerate()
