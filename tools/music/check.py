"""Checks the music with numbers, because a script cannot listen.

    python3 tools/music/check.py menu play_1

It looks for wrong notes, stems that vanish on a phone speaker, sound that cancels in mono, and bad joins.
"""

import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

import numpy as np
import soundfile

import make_music
from mixer import RATE, chord, loudness, shape, true_peak

LETTERS = "C C# D Eb E F F# G Ab A Bb B".split()
LEADS = ("squeeze", "whistle", "theremin", "vibes", "toy", "bottle")
PHONE = [("cut low", 220, 0.7, 0), ("cut low", 220, 0.7, 0), ("bell", 1000, 0.6, 2)]  # Roughly what a phone can play.


def spell(note):
    return f"{LETTERS[note % 12]}{note // 12 - 1}"


def wrong_notes(song):
    """Long or strong notes that are outside the chord, and pairs that grate against each other."""
    found = []
    held = []
    for stem, beat, beats, note in song.notes:
        root, tones = chord(song.chord_at(beat))
        colour = {(root + 9) % 12, (root + 2) % 12} if 3 not in [(t - root) % 12 for t in tones] else {(root + 2) % 12}
        strong = beat % 2 == 0 or beats >= 0.9
        if strong and note % 12 not in set(tones) | colour:
            found.append(f"bar {int(beat // 4) + 1} beat {beat % 4 + 1:g}: {stem} {spell(note)} over {song.chord_at(beat)}")
        if beats >= 0.4 and stem != "bass":
            held.append((beat, beat + beats, note, stem))
    held.sort()
    for i, (a, b, note, stem) in enumerate(held):
        for c, d, other, second in held[i + 1:]:
            if c >= b:
                break
            if min(b, d) - c >= 0.4 and abs(note - other) in (1, 13) and stem != second:
                found.append(f"bar {int(c // 4) + 1} beat {c % 4 + 1:g}: {stem} {spell(note)} rubs {second} {spell(other)}")
    return sorted(set(found), key=lambda line: int(line.split()[1]))


def check(name):
    song, _, heard = make_music.make(name)
    sound, _ = soundfile.read(make_music.OUT / f"{name}.ogg", always_2d=True)
    lines = [f"===== {name}: {len(sound) / RATE:.2f} s, {loudness(sound):.1f} LUFS, true peak {true_peak(sound):.1f} dB"]
    mono = np.repeat(sound.mean(axis=1, keepdims=True), 2, axis=1)
    crest = 20 * np.log10(np.abs(sound).max() / np.sqrt(np.mean(sound ** 2)))
    lines.append(f"mono loses {loudness(sound) - loudness(mono):.1f} dB, left and right alike {np.corrcoef(sound.T)[0, 1]:.2f}, "
        f"left minus right {20 * np.log10(np.std(sound[:, 0]) / np.std(sound[:, 1])):.1f} dB, crest {crest:.1f} dB, "
        f"phone loses {loudness(sound) - loudness(shape(sound, PHONE)):.1f} dB")
    if name in make_music.LOOPS:
        jump = np.abs(sound[0] - sound[-1]).max()
        around = np.vstack([sound[-2000:], sound[:2000]])
        steps = np.abs(np.diff(around, axis=0)).max(axis=1)
        lines.append(f"join: step {jump:.4f}, usual step nearby {np.median(steps):.4f}, biggest nearby {steps.max():.4f}, "
            f"loudness either side {20 * np.log10(np.std(around[:2000]) / np.std(around[2000:])):.1f} dB")
    lines.append("stem        full   phone  | loudness in each 8 bars")
    for stem, track in sorted(heard.items(), key=lambda pair: -loudness(shape(pair[1], PHONE))):
        parts = np.array_split(track, max(1, song.bars // 8))
        row = " ".join(f"{max(-60, 10 * np.log10(np.mean(part ** 2) + 1e-9)):6.1f}" for part in parts)
        lines.append(f"{stem:10s} {loudness(track):6.1f} {loudness(shape(track, PHONE)):6.1f}  | {row}")
    leads = [track for stem, track in heard.items() if stem in LEADS]
    rest = [track for stem, track in heard.items() if stem not in LEADS]
    if leads and rest:
        front, back = (np.sum(shape(sum(group), PHONE) ** 2, axis=1) for group in (leads, rest))
        size = int(2 * song.beat * RATE)
        front, back = (np.add.reduceat(part, np.arange(0, len(part), size)) for part in (front, back))
        ahead = 10 * np.log10((front + 1e-9) / (back + 1e-9))
        lines.append("tune over band on a phone, each half bar: " + " ".join(f"{a:.0f}" for a in ahead))
    lines += wrong_notes(song)
    return "\n".join(lines)


if __name__ == "__main__":
    wanted = sys.argv[1:] or list(make_music.TRACKS)
    with ProcessPoolExecutor(min(len(wanted), 4)) as crew:
        print("\n".join(crew.map(check, wanted)))
