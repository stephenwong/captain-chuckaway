"""Makes the placeholder sounds in game/sounds. Run it again only to change them."""

import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "game" / "sounds"


def save(name, seconds, sample):
    values = [sample(i / RATE) for i in range(int(RATE * seconds))]
    peak = max(abs(v) for v in values)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(b"".join(struct.pack("<h", int(v / peak * 30000)) for v in values))


def tone(t, pitch, fade):
    return math.sin(math.tau * pitch * t) * math.exp(-t * fade)


def drop_tone(t, high, low, fade):
    """A tone that slides from high to low, like something heavy landing."""
    slide = 18.0
    phase = low * t + (high - low) * (1 - math.exp(-slide * t)) / slide
    return math.sin(math.tau * phase) * math.exp(-t * fade)


def rumble(softness):
    """Noise with the hiss taken out."""
    state = 0.0

    def step():
        nonlocal state
        state += (random.uniform(-1, 1) - state) * softness
        return state

    return step


def main():
    random.seed(1)
    OUT.mkdir(parents=True, exist_ok=True)
    hiss = rumble(0.5)
    save("land_metal", 0.4, lambda t: drop_tone(t, 190, 70, 12) + 0.25 * tone(t, 431, 16)
         + 0.15 * tone(t, 1013, 22) + 0.6 * hiss() * math.exp(-t * 60))
    dull = rumble(0.08)
    save("land_soft", 0.35, lambda t: drop_tone(t, 120, 55, 14) + 2.0 * dull() * math.exp(-t * 22))
    # The crunch is a run of short random cracks after the slam.
    cracks = [(random.uniform(0.02, 0.45), random.uniform(0.3, 1.0)) for _ in range(26)]
    grit = rumble(0.45)

    def crush(t):
        crunch = sum(size * math.exp(-(t - at) * 70) for at, size in cracks if t >= at)
        return (1.6 * drop_tone(t, 130, 38, 5) + 0.9 * grit() * (crunch + math.exp(-t * 25))
                + 0.2 * tone(t, 317, 7) + 0.12 * tone(t, 743, 9))

    save("crush", 0.9, crush)
    save("chain", 0.6, lambda t: tone(t, 523, 7) + 0.7 * tone(t, 784, 7) + 0.3 * tone(t, 1568, 11))
    # Whole numbers of cycles in one second, so the hum loops without a click.
    save("hum", 1.0, lambda t: (math.sin(math.tau * 110 * t) + 0.6 * math.sin(math.tau * 165 * t)
                                + 0.4 * math.sin(math.tau * 220 * t))
         * (0.75 + 0.25 * math.sin(math.tau * 6 * t)))


if __name__ == "__main__":
    main()
