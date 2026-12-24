"""Makes the placeholder sounds for Core Drop. Run it again only to change them."""

import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent / "sounds"


def save(name, seconds, sample):
    values = [math.tanh(1.6 * sample(i / RATE)) for i in range(int(RATE * seconds))]
    peak = max(abs(v) for v in values)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as out:
        out.setparams((1, 2, RATE, 0, "NONE", ""))
        out.writeframes(b"".join(struct.pack("<h", int(v / peak * 30000)) for v in values))


def slide(t, high, low, rate):
    """Sine whose pitch falls from high to low."""
    return math.sin(math.tau * (low * t + (high - low) * (1 - math.exp(-rate * t)) / rate))


def noise(softness):
    state = 0.0

    def step():
        nonlocal state
        state += (random.uniform(-1, 1) - state) * softness
        return state

    return step


random.seed(4)
air, grit = noise(0.25), noise(0.5)
HIT = 0.14  # The suck-in lasts this long before the boom. It matches SWELL in core_game.gd.


def implode(t):
    if t < HIT:
        rise = (t / HIT) ** 2
        return rise * (1.4 * air() + 0.5 * math.sin(math.tau * (150 * t + 1400 * t * t)))
    t -= HIT
    # The 160 Hz part is there because phone speakers cannot play the deepest notes.
    return (1.5 * slide(t, 170, 42, 16) * math.exp(-t * 5) + 0.7 * slide(t, 420, 160, 20) * math.exp(-t * 9)
            + 1.3 * grit() * math.exp(-t * 26))


def finale(t):
    notes = [(0.0, 262), (0.12, 330), (0.24, 392), (0.36, 523), (0.36, 659), (0.36, 784)]
    ring = sum(math.sin(math.tau * pitch * (t - at)) * math.exp(-(t - at) * 2.6) for at, pitch in notes if t >= at)
    return 0.35 * ring + 0.9 * slide(t, 140, 40, 8) * math.exp(-t * 4)


save("implode", 0.95, implode)
save("win", 1.8, finale)
