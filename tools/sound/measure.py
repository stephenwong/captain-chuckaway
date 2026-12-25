"""Checks the sounds by numbers, for whoever cannot listen to them.

Prints the length, peak, loudness on headphones and on a phone speaker, how bright each sound is,
and how soon it starts. Exits with an error if anything clips, clicks at an end or has a gap in a
loop. Run it with the names of wav files, or with nothing to check them all.
"""

import sys
from pathlib import Path

import numpy as np

import kit
from make_sfx import LOOPS, OUT


def check(path):
    sound, rate = kit.read(path)
    level = np.abs(sound) if sound.ndim == 1 else np.abs(sound).max(axis=1)
    mono = sound if sound.ndim == 1 else sound.mean(axis=1)
    power = np.abs(np.fft.rfft(mono)) ** 2
    f = np.fft.rfftfreq(len(mono), 1 / rate)
    peak, top = level.max(), int(np.argmax(level))
    starts = int(np.argmax(level > peak * 0.1))
    faults = []
    if peak > 0.95:
        faults.append("too close to clipping")
    if path.stem in LOOPS:
        jump = np.abs(sound[0] - sound[-1]).max()
        usual = np.abs(np.diff(sound, axis=0)).max()
        if jump > usual * 1.05:
            faults.append(f"loop jumps by {jump:.3f}")
    elif max(level[0], level[-1]) > 0.004:
        faults.append("clicks at an end")
    if abs(mono.mean()) > 0.02:
        faults.append("sits off centre")
    print(f"{path.stem:18} {len(mono) / rate:5.2f}s  peak {peak:.2f}  loud {kit.loudness(sound, False):6.1f}"
          f"  phone {kit.loudness(sound):6.1f}  middle pitch {(f * power).sum() / power.sum():5.0f} Hz"
          f"  starts {starts / rate * 1000:5.1f} ms  top {top / rate * 1000:6.1f} ms  {'; '.join(faults)}")
    return faults


if __name__ == "__main__":
    files = [Path(p) for p in sys.argv[1:]] or sorted(OUT.glob("*.wav"))
    print(f"{len(files)} sounds, {sum(p.stat().st_size for p in files) / 1e6:.1f} MB")
    sys.exit(any([check(p) for p in files]))
