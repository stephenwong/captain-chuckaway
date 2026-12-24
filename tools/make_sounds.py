"""Makes the placeholder sounds in game/sounds. Run it again only to change them."""

import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "game" / "sounds"
SWELL = 0.14  # The suck-in before the boom. It matches SWELL in game/implosion.gd.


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


def drop_tone(t, high, low, fade, slide=18.0):
    """A tone that slides from high to low, like something heavy landing."""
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
    # The crunch is a run of short random cracks after the slam.
    cracks = [(random.uniform(0.02, 0.45), random.uniform(0.3, 1.0)) for _ in range(26)]
    grit = rumble(0.45)

    def crush(t):
        crunch = sum(size * math.exp(-(t - at) * 70) for at, size in cracks if t >= at)
        return (1.6 * drop_tone(t, 130, 38, 5) + 0.9 * grit() * (crunch + math.exp(-t * 25))
                + 0.2 * tone(t, 317, 7) + 0.12 * tone(t, 743, 9))

    save("crush", 0.9, crush)
    save("chain", 0.6, lambda t: tone(t, 523, 7) + 0.7 * tone(t, 784, 7) + 0.3 * tone(t, 1568, 11))
    random.seed(4)
    air, grit = rumble(0.25), rumble(0.5)

    def implode(t):
        if t < SWELL:
            rise = (t / SWELL) ** 2
            return rise * (1.4 * air() + 0.5 * math.sin(math.tau * (150 * t + 1400 * t * t)))
        t -= SWELL
        # The 160 Hz part is there because phone speakers cannot play the deepest notes.
        return (1.5 * drop_tone(t, 170, 42, 5, 16) + 0.7 * drop_tone(t, 420, 160, 9, 20)
                + 1.3 * grit() * math.exp(-t * 26))

    def win(t):
        notes = [(0.0, 262), (0.12, 330), (0.24, 392), (0.36, 523), (0.36, 659), (0.36, 784)]
        ring = sum(tone(t - at, pitch, 2.6) for at, pitch in notes if t >= at)
        return 0.35 * ring + 0.9 * drop_tone(t, 140, 40, 4, 8)

    save("implode", 0.95, lambda t: math.tanh(1.6 * implode(t)))
    save("win", 1.8, lambda t: math.tanh(1.6 * win(t)))


if __name__ == "__main__":
    main()
