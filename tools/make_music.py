"""Writes the music in game/audio/music. Run it again only to change a tune.

    python3 tools/make_music.py            every track
    python3 tools/make_music.py menu win   only those

Needs numpy, scipy and soundfile. The tunes are here, the instruments and the mixing desk are in tools/music.
Notes are written as name/beats, a dash is a rest, and | ends a bar.
"""

import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "music"))

import numpy as np
import soundfile

import instruments as band
from mixer import RATE, Song, chord, loudness, mix, number, read_line, true_peak

OUT = Path(__file__).resolve().parent.parent / "game" / "audio" / "music"

# "Cap-tain Chuck-a-WAY!" Five notes, the last one a jump up. Every track is built from it.
THEME = """G4/.5 C5/.5 E5/.5 C5/.5 G5/1 -/1 | A5/.5 G5/.5 E5/.5 C#5/.5 E5/1 -/1 |
    D5/.5 E5/.5 F#5/.5 D5/.5 A5/1 -/1 | B5/.5 A5/.5 G5/.5 F5/.5 D5/.5 B4/1 -/.5 |
    G4/.5 C5/.5 E5/.5 C5/.5 G5/1 -/.5 G5/.5 | A5/1 C6/.5 A5/.5 F5/1.5 F5/.5 |
    F#5/.5 A5/.5 C6/.5 A5/.5 G5/1 E5/1 | D5/.5 E5/.5 F5/.5 B4/.5 C5/1 -/1"""
THEME_CHORDS = "C | A7 | D7 | G7 | C | F | F#o C | G7 C"
THEME_BELOW = """E4/.5 G4/.5 C5/.5 G4/.5 E5/1 -/1 | E5/.5 E5/.5 C#5/.5 A4/.5 C#5/1 -/1 |
    A4/.5 C5/.5 D5/.5 A4/.5 F#5/1 -/1 | G5/.5 F5/.5 D5/.5 B4/.5 B4/.5 G4/1 -/.5 |
    E4/.5 G4/.5 C5/.5 G4/.5 E5/1 -/.5 E5/.5 | F5/1 A5/.5 F5/.5 C5/1.5 C5/.5 |
    Eb5/.5 F#5/.5 A5/.5 F#5/.5 E5/1 C5/1 | B4/.5 C5/.5 D5/.5 G4/.5 E4/1 -/1"""
MIDDLE = """A5/1.5 G5/.5 F5/1 A5/1 | C6/1.5 B5/.5 A5/2 | G5/1.5 F#5/.5 G5/1 E5/1 | G5/1 E5/1 C#5/1.5 -/.5 |
    D5/.5 F5/.5 A5/1 A5/1 G5/.5 F5/.5 | Ab5/1.5 G5/.5 F5/1.5 -/.5 |
    E5/.5 G5/.5 C6/1 F#5/.5 A5/.5 C6/1 | B5/.5 B5/.5 B5/.5 A5/.5 B5/1 -/1"""
MIDDLE_CHORDS = "F | F#o | C | A7 | Dm | Fm6 | C D7 | G7"
# "Jingle Bells" (James Pierpont, 1857) is old enough to belong to everyone.
BELLS = """E5/.5 E5/.5 E5/1 E5/.5 E5/.5 E5/1 | E5/.5 G5/.5 C5/.75 D5/.25 E5/1.5 -/.5 |
    F5/.5 F5/.5 F5/.75 F5/.25 F5/.5 E5/.5 E5/.5 E5/.25 E5/.25 | E5/.5 D5/.5 D5/.5 E5/.5 D5/1 G5/.9 -/.1 |
    E5/.5 E5/.5 E5/1 E5/.5 E5/.5 E5/1 | E5/.5 G5/.5 C5/.75 D5/.25 E5/1.5 -/.5 |
    F5/.5 F5/.5 F5/.75 F5/.25 F5/.5 E5/.5 E5/.5 E5/.25 E5/.25 | G5/.5 G5/.5 F5/.5 D5/.5 C5/1 -/1"""
BELLS_BELOW = """C5/.5 C5/.5 C5/1 C5/.5 C5/.5 C5/1 | C5/.5 E5/.5 G4/.75 B4/.25 C5/1.5 -/.5 |
    A4/.5 A4/.5 A4/.75 A4/.25 A4/.5 G4/.5 G4/.5 G4/.25 G4/.25 | C5/.5 A4/.5 A4/.5 C5/.5 B4/1 B4/.9 -/.1 |
    C5/.5 C5/.5 C5/1 C5/.5 C5/.5 C5/1 | C5/.5 E5/.5 G4/.75 B4/.25 C5/1.5 -/.5 |
    A4/.5 A4/.5 A4/.75 A4/.25 A4/.5 G4/.5 G4/.5 G4/.25 G4/.25 | D5/.5 D5/.5 B4/.5 B4/.5 E4/1 -/1"""
BELLS_CHORDS = "C | C | F C | D7 G7 | C | C | F C | G7 C"


# ---------------------------------------------------------------- the players


def play(song, stem, voice, text, bar, size=1.0, side=0.0, up=0, short=0.93, late=0.0, loose=0.005, held=True):
    """One player reads a line. voice(note, seconds, strength 0 to 1, take) makes each sound."""
    notes = read_line(text)
    for (beat, beats, pitch), after in zip(notes, notes[1:] + [None]):
        at = bar * 4 + beat
        again = after and after[2] == pitch and after[0] - beat - beats < 0.01
        strong = 1.0 if beat % 2 == 0 else 0.88 if beat % 1 == 0 else 0.78
        strong *= 1 + 0.012 * np.clip(pitch - 74, -8, 8)
        hard = [0.4, 0.7, 1.0][int(np.clip((strong - 0.72) * 9, 0, 2))]
        # The same note twice needs a gap, or it runs together into one long note.
        seconds = round(max(0.06, song.length(at, beats) * short - (0.07 if again else 0)), 2)
        song.add(stem, voice(pitch + up, seconds, hard, song.take()), at, size * strong, side, loose, late)
        if held:
            song.note(stem, at, beats * short, pitch + up)


def sing(song, stem, kind, text, bar, size=1.0, side=0.0, up=0, short=0.95):
    """The same, but in one breath so the notes slide into each other."""
    notes = read_line(text)
    first = notes[0][0]
    zero = song.seconds(bar * 4 + first)
    phrase = []
    for beat, beats, pitch in notes:
        at = bar * 4 + beat
        start = song.seconds(at) - zero + (song.dice.normal(0, 0.006) if phrase else 0)
        strong = (1.0 if beat % 1 == 0 else 0.86) * (1 + 0.01 * np.clip(pitch - 74, -8, 8))
        phrase.append((max(0, start), song.length(at, beats) * short, pitch + up, strong))
        song.note(stem, at, beats * short, pitch + up)
    joined = [(a, min(b, c[0] - a) if c else b, n, v) for (a, b, n, v), c in zip(phrase, phrase[1:] + [None])]
    song.add(stem, band.line(joined, kind), bar * 4 + first, size, side, loose=0)


def on_time(sound):
    """For things that ring by themselves, so the written length does not matter."""
    return lambda note, seconds, hard, take: sound(note, hard, take)


def bass_note(song, beat, beats, pitch, size=1.0, tuba=0.0):
    seconds = round(song.length(beat, beats) * (0.72 if beats <= 1 else 0.86), 2)
    song.add("bass", band.bass(pitch, seconds, 0.7 if size >= 1 else 0.4, song.take()), beat, size, 0, 0.004, 0.002)
    song.note("bass", beat, beats * 0.9, pitch)
    if tuba:
        song.add("tuba", band.horn(pitch, round(seconds * 0.75, 2), 0.7, song.take()), beat, tuba * size, 0.12, 0.006, 0.004)


def low(root, floor=36):
    return floor + (root - floor) % 12


def walking_bass(song, first, last, walks=(), tuba=0.0, stop=()):
    """Root, then fifth, with a run of three steps up into the next chord where asked."""
    for bar in range(first, last):
        if bar in stop:
            continue
        beat = bar * 4
        here, there = song.chord_at(beat), song.chord_at(beat + 2)
        after = low(chord(song.chord_at(beat + 4))[0])
        root = low(chord(here)[0])
        bass_note(song, beat, 1.0, root, 1.05, tuba)
        if here != there:
            bass_note(song, beat + 2, 1.0, low(chord(there)[0]), 1.0, tuba)
        elif bar not in walks:
            fifth = chord(here)[1][2]
            bass_note(song, beat + 2, 1.0, low(fifth, 33), 0.95, tuba)
        if bar in walks:
            goal = after if after - 5 >= 33 else after + 12
            for spot, step in ((2, -5), (3, -3), (3.5, -1)):
                if spot != 2 or here == there:
                    bass_note(song, beat + spot, 0.9 if spot == 2 else 0.5, goal + step, 0.95, tuba * 0.8)
        elif bar % 2 == 0:
            bass_note(song, beat + 3.5, 0.45, after - 1, 0.62)


def strum(song, beat, name, size=1.0, down=True, voice=band.uke, stem="uke", side=-0.32, middle=66, seconds=0.32):
    notes = song.voicing(name, middle, 4 if voice is band.uke else 3)
    for i, pitch in enumerate(notes if down else notes[::-1]):
        sound = voice(pitch, seconds, 0.7 if size >= 0.9 else 0.4, song.take())
        song.add(stem, sound, beat, size * (1 - 0.06 * i), side, 0.001, 0.011 * i)
        song.note(stem, beat, 0.3, pitch)


def chops(song, first, last, size=1.0, extra=True, stop=()):
    for bar in range(first, last):
        if bar in stop:
            continue
        for spot in (1, 3):
            strum(song, bar * 4 + spot, song.chord_at(bar * 4 + spot), size)
        if extra and bar % 2:
            strum(song, bar * 4 + 3.5, song.chord_at(bar * 4 + 3), size * 0.55, down=False, seconds=0.2)


def brush(song, first, last, size=1.0, stop=()):
    """Swish, then a small flick on the off beat. The second and fourth beats are the strong ones."""
    for bar in range(first, last):
        if bar in stop:
            continue
        for spot in range(4):
            strong = 1.0 if spot % 2 else 0.6
            song.add("lid", band.lid(0.22 if spot % 2 else 0.14, strong, song.take(5)), bar * 4 + spot, size * strong, 0.38, 0.005)
            if spot % 2 or song.dice.random() < 0.6:
                song.add("lid", band.lid(0.09, 0.6, song.take(5)), bar * 4 + spot + 0.5, size * 0.5, 0.38, 0.005)


def boots(song, first, last, size=1.0, claps=0.0, stop=()):
    for bar in range(first, last):
        if bar in stop:
            continue
        for spot in (0, 2):
            song.add("stomp", band.stomp(song.take(4)), bar * 4 + spot, size * (1 if spot == 0 else 0.85), -0.05, 0.003)
        if claps:
            for spot in (1, 3):
                song.add("clap", band.clap(song.take(5)), bar * 4 + spot, claps, 0.15, 0.004)


def knock(song, beat, size=1.0):
    """Knock knock: the cheeky answer at the end of the tune."""
    song.add("block", band.block(830, song.take()), beat, size, -0.2, 0.002)
    song.add("block", band.block(620, song.take()), beat + 0.5, size, 0.25, 0.002)


def fill(song, beat, size=1.0):
    """Someone falls down a short flight of tins."""
    steps = ((0, 1040, -0.5), (0.25, 930, -0.3), (0.5, 830, -0.1), (0.75, 700, 0.1), (1.0, 620, 0.3), (1.5, 520, 0.5))
    for i, (spot, pitch, side) in enumerate(steps):
        song.add("block", band.block(pitch, song.take()), beat + spot, size * (0.65 + 0.07 * i), side, 0.004)
    song.add("clank", band.clank(song.take()), beat + 1.5, size * 0.8, 0.45)


def pickup(song, beat, size=0.75):
    """A little tock-a-tock that points at the next line."""
    for spot, pitch, strong in ((0, 930, 0.6), (0.25, 930, 0.5), (0.5, 760, 0.9)):
        song.add("block", band.block(pitch, song.take()), beat + spot, size * strong, 0.3 - 0.5 * spot, 0.003)


RIFFS = (
    ((0.5, 1, 0.6), (1, 2, 1.0), (1.5, 0, 0.6), (2.5, 1, 0.6), (3, 2, 0.95), (3.5, 1, 0.5)),
    ((0.5, 0, 0.55), (1, 1, 0.95), (2.5, 2, 0.75), (3, 1, 0.9), (3.5, 0, 0.55)),
    ((1, 2, 0.95), (1.5, 1, 0.6), (2, 0, 0.7), (3, 1, 0.95), (3.5, 2, 0.6)),
    ((0.5, 1, 0.6), (1, 2, 1.0), (2.5, 2, 0.7), (3, 1, 0.9)),
)


def tapping(song, first, last, stem="pipe", sound=band.pipe, middle=74, size=1.0, wide=0.5, order=(0, 1, 0, 2), stop=()):
    """Tapped pipes: a bouncing pattern that fits around the bass."""
    for bar in range(first, last):
        if bar in stop:
            continue
        for spot, which, strong in RIFFS[order[(bar - first) % len(order)]]:
            notes = song.voicing(song.chord_at(bar * 4 + spot), middle)
            pitch = notes[which % len(notes)]
            song.add(stem, sound(pitch, 0.7 if strong > 0.8 else 0.3, song.take(4)), bar * 4 + spot, size * strong,
                (-wide, 0.05, wide)[which % 3], 0.005)
            song.note(stem, bar * 4 + spot, 0.4, pitch)


def cushion(song, first, last, middle=62, size=1.0):
    """Long soft chords behind the tune."""
    beat = first * 4
    while beat < last * 4:
        name, long = song.chord_at(beat), 2
        while beat + long < last * 4 and song.chord_at(beat + long) == name and long < 4:
            long += 2
        for i, pitch in enumerate(song.voicing(name, middle)):
            sound = band.pad(pitch, round(long * song.beat, 2), song.take())
            song.add("pad", sound, beat, size, (-0.6, 0.1, 0.6)[i % 3], 0.006)
            song.note("pad", beat, long, pitch)
        beat += long


def bells(song, first, last, size=1.0, busy=True):
    for bar in range(first, last):
        for spot in np.arange(0, 4, 0.5 if busy else 1):
            strong = 1.0 if spot % 1 == 0 else 0.5
            song.add("sleigh", band.sleigh(strong, song.take(6)), bar * 4 + spot, size * strong, -0.25, 0.005)


# ---------------------------------------------------------------- the desk settings

# Loudness against the rest of the band, how much room, and tone.
DESK = {
    "bass": (-20.5, 0.05, [("bell", 700, 0.8, 2.5)]),
    "tuba": (-25.0, 0.16, [("cut low", 60, 0.7, 0), ("bell", 480, 0.8, 3)]),
    "stomp": (-26.5, 0.12, [("bell", 300, 0.8, 3)]),
    "clap": (-29.0, 0.35, []),
    "lid": (-32.0, 0.10, [("cut low", 1200, 0.7, 0)]),
    "block": (-27.0, 0.30, []),
    "clank": (-31.0, 0.35, []),
    "crash": (-27.0, 0.25, [("cut low", 400, 0.7, 0)]),
    "sleigh": (-31.0, 0.20, [("cut low", 2500, 0.7, 0)]),
    "shaker": (-34.0, 0.12, []),
    "uke": (-25.5, 0.14, [("cut low", 170, 0.7, 0)]),
    "nylon": (-23.5, 0.16, [("cut low", 130, 0.7, 0)]),
    "pipe": (-26.0, 0.24, [("cut low", 250, 0.7, 0)]),
    "log": (-25.0, 0.20, []),
    "glass": (-28.0, 0.28, []),
    "glock": (-28.5, 0.32, []),
    "vibes": (-23.0, 0.28, []),
    "pad": (-29.0, 0.35, [("cut low", 200, 0.7, 0), ("cut high", 3500, 0.7, 0)]),
    "horn": (-25.5, 0.30, [("cut low", 150, 0.7, 0)]),
    "bottle": (-23.0, 0.26, []),
    "toy": (-22.5, 0.20, []),
    "whistle": (-21.5, 0.34, []),
    "theremin": (-20.5, 0.40, []),
    "squeeze": (-19.5, 0.20, [("cut low", 180, 0.7, 0), ("bell", 2600, 1.0, -1.5)]),
    "spring": (-29.0, 0.30, []),
}


def desk(**changes):
    """The usual settings with some stems turned up or down."""
    return {name: (loud + changes.get(name, 0), wet, steps) for name, (loud, wet, steps) in DESK.items()}


# ---------------------------------------------------------------- the songs


def tune_first(song, bar):
    """The tune, whistled, with a toy piano underneath and bottles that answer back."""
    sing(song, "whistle", "whistle", THEME, bar, 1.0, 0.05, up=12)
    play(song, "toy", on_time(band.toy_piano), THEME, bar, 0.9, -0.12)
    play(song, "bottle", lambda n, s, h, t: band.bottle(n, s, t), """-/3 E4/.5 G4/.5 | -/3 E4/.5 C#4/.5 | -/3 F#4/.5 A4/.5 | -/3.5 G4/.5 |
        -/2.5 E4/.5 G4/.5 -/.5 | -/2 A4/1 -/1 | -/4 | -/4""", bar, 1.0, 0.4, late=0.006)


def tune_last(song, bar):
    """Everybody plays the tune, with brass sliding down behind it."""
    play(song, "squeeze", band.squeezebox, THEME, bar, 1.2, 0.1)
    play(song, "squeeze", band.squeezebox, THEME_BELOW, bar, 0.6, -0.45, late=0.006)
    play(song, "glock", on_time(band.glock), THEME, bar, 0.9, 0.35, up=12)
    play(song, "horn", lambda n, s, h, t: band.horn(n, s, 0.5, t, 30.0), """G4/2.5 -/1.5 | G4/2.5 -/1.5 | F#4/2.5 -/1.5 | F4/2.5 -/1.5 |
        E4/2.5 -/1.5 | F4/2 A4/1.5 -/.5 | Eb4/2 E4/2 | D4/2 E4/1 -/1""", bar, 1.0, -0.3, late=0.008)
    sing(song, "whistle", "whistle", """-/3 E6/.5 G6/.5 | A6/1 -/2 C#6/.5 E6/.5 | F#6/1 -/2 F#6/.5 A6/.5 | B6/1 -/3 |
        -/3 E6/.5 G6/.5 | C7/2 A6/1 -/1 | -/4 | -/4""", bar, 0.72, 0.3)


def big_finish(song, bar):
    """The last bar rolls over into the first."""
    fill(song, bar * 4 + 2.5, 1.0)
    bass_note(song, bar * 4, 0.9, 43, 1.0, 0.9)
    bass_note(song, bar * 4 + 2, 0.9, 36, 1.0, 0.9)
    for spot, pitch in ((3, 43), (3.33, 45), (3.66, 47)):
        bass_note(song, bar * 4 + spot, 0.33, pitch, 0.95, 0.8)
    play(song, "glock", on_time(band.glock), "-/3 G5/.25 A5/.25 B5/.25 D6/.25", bar, 0.8, 0.35, up=12, held=False)


def menu(festive=False):
    chords = f"{THEME_CHORDS} | {BELLS_CHORDS if festive else MIDDLE_CHORDS} | {THEME_CHORDS}"
    song = Song(92, 24, chords, swing=0.63, seed=11)
    halt = (15,)
    walking_bass(song, 0, 24, walks=(3, 9, 13) if festive else (3, 11), tuba=0.0, stop=halt + (23,))
    for bar in (0, 1, 2, 3, 4, 5, 6):
        root = low(chord(song.chord_at((16 + bar) * 4))[0])
        song.add("tuba", band.horn(root, 0.42, 0.7, song.take()), (16 + bar) * 4, 1.0, 0.12)
        there = song.chord_at((16 + bar) * 4 + 2)
        second = low(chord(there)[0]) if there != song.chord_at((16 + bar) * 4) else low(chord(there)[1][2], 33)
        song.add("tuba", band.horn(second, 0.36, 0.6, song.take()), (16 + bar) * 4 + 2, 0.85, 0.12)
    chops(song, 0, 24, 0.95, stop=halt)
    brush(song, 0, 8, 0.8)
    brush(song, 8, 16, 0.9, stop=halt)
    brush(song, 16, 24, 1.15)
    boots(song, 0, 8, 0.8)
    boots(song, 8, 16, 0.9, stop=halt)
    boots(song, 16, 24, 1.15, claps=1.0)
    tune_first(song, 0)
    knock(song, 7 * 4 + 3)
    for bar in (3, 11, 19):
        pickup(song, bar * 4 + 3)
    if festive:
        play(song, "squeeze", band.squeezebox, BELLS, 8, 1.0, 0.1)
        play(song, "squeeze", band.squeezebox, BELLS_BELOW, 8, 0.5, -0.45, late=0.006)
        play(song, "glock", on_time(band.glock), BELLS, 8, 1.0, 0.35, up=12)
        bells(song, 0, 8, 0.6, busy=False)
        bells(song, 8, 24, 1.0)
    else:
        play(song, "squeeze", band.squeezebox, MIDDLE, 8, 1.0, 0.0)
        play(song, "glock", on_time(band.glock), """-/2.5 C6/.5 F6/1 | -/3 Eb6/.5 C6/.5 | -/2.5 E6/.5 C6/1 | -/2.5 E6/.5 G6/1 |
            -/2.5 F6/.5 D6/1 | -/2.5 D6/.5 Ab5/1 | -/4 | -/4""", 8, 0.8, 0.4)
    for first, last in ((8, 10), (11, 14)) if festive else ((8, 15),):
        cushion(song, first, last)
    tapping(song, 8, 15, size=0.9, order=(3, 1, 3, 2))
    tapping(song, 16, 23, size=0.9, order=(0, 1, 0, 2))
    # Everyone stops together, then the tins fall down the stairs into the last verse.
    if festive:
        for spot, pitch in ((0, 43), (1, 38), (2, 36)):
            bass_note(song, 60 + spot, 0.9, pitch, 1.0, 0.8)
            strum(song, 60 + spot, song.chord_at(60 + spot), 1.0)
            song.add("stomp", band.stomp(song.take()), 60 + spot, 1.0)
    else:
        for i, spot in enumerate((0, 0.5, 1, 1.5, 2)):
            bass_note(song, 60 + spot, 0.45, (43, 43, 43, 38, 43)[i], 1.0, 0.8)
            strum(song, 60 + spot, "G7", 1.0, seconds=0.2)
            song.add("stomp", band.stomp(song.take()), 60 + spot, 0.9)
            song.add("clap", band.clap(song.take()), 60 + spot, 0.8, 0.15)
    fill(song, 60 + 2.5, 1.0)
    song.add("crash", band.crash(0), 64, 1.0, 0.3)
    song.add("crash", band.crash(1), 0, 0.5, 0.3)
    tune_last(song, 16)
    big_finish(song, 23)
    return song, desk(squeeze=2.0, whistle=0.5, pipe=-1.0, pad=-3.5, uke=-0.5, bass=-0.5, clap=2.5, crash=1.5, tuba=1.0), -15.0


def menu_festive():
    return menu(festive=True)


def play_1():
    """Mostly rhythm. The tune only peeks out, so the junk can be heard."""
    chords = f"""C | A7 | D7 | G7 | C | A7 | D7 G7 | C | F | F#o | C | A7 | D7 | G7 | C | G7 |
        Am | E7 | Am | D7 | F | F#o | C A7 | D7 G7 | {THEME_CHORDS}"""
    song = Song(90, 32, chords, swing=0.64, seed=21)
    walking_bass(song, 0, 32, walks=(3, 7, 11, 15, 19, 27), stop=(31,))
    chops(song, 4, 16, 0.85, stop=(15,))
    chops(song, 24, 32, 0.9, stop=(31,))
    brush(song, 0, 32, 0.9, stop=(31,))
    boots(song, 0, 16, 0.9, stop=(15,))
    boots(song, 16, 24, 0.6)
    boots(song, 24, 31, 1.0, claps=0.55)
    tapping(song, 0, 8, size=1.0)
    tapping(song, 8, 15, stem="glass", sound=band.glass, middle=79, size=0.9, order=(3, 1, 2, 1))
    tapping(song, 16, 24, stem="log", sound=band.log, middle=64, size=1.0, order=(1, 2, 1, 0), wide=0.45)
    tapping(song, 24, 31, size=0.85, order=(3, 1, 3, 2))
    cushion(song, 8, 15, size=1.0)
    cushion(song, 20, 24, size=0.8)
    blow = lambda n, s, h, t: band.bottle(n, s, t)
    play(song, "bottle", blow, """-/2 C5/.5 E5/.5 G5/1 | -/2 C#5/.5 E5/.5 G5/1 | F#5/.5 D5/.5 A4/1 F5/.5 D5/.5 B4/1 | C5/1.5 -/2.5""", 4, 1.0, 0.3)
    play(song, "squeeze", band.squeezebox, """A4/1 C5/.5 F5/1.5 -/1 | Eb5/1.5 C5/.5 A4/1 -/1 | G4/1 C5/.5 E5/1.5 -/1 | C#5/1.5 A4/.5 G4/1 -/1 |
        F#4/.5 A4/.5 D5/1.5 -/1.5 | B4/.5 D5/.5 F5/1.5 -/1.5 | E5/.5 D5/.5 C5/1 -/2 | -/4""", 8, 1.0, -0.15)
    tiptoe = """A4/.5 -/.5 C5/.5 -/.5 E5/.5 D#5/.5 E5/.5 -/.5 | B4/.5 -/.5 D5/.5 -/.5 E5/.5 D#5/.5 E5/.5 -/.5 |
        A4/.5 -/.5 C5/.5 -/.5 E5/.5 -/.5 A5/.5 -/.5 | F#5/.5 -/.5 D5/.5 -/.5 C5/1 -/1 |
        A4/.5 -/.5 C5/.5 -/.5 F5/.5 E5/.5 F5/.5 -/.5 | A4/.5 -/.5 C5/.5 -/.5 Eb5/.5 D5/.5 Eb5/.5 -/.5 |
        E5/.5 C5/.5 G4/1 C#5/.5 E5/.5 G5/1 | F#5/.5 D5/.5 A4/1 B4/.5 D5/.5 F5/1"""
    play(song, "toy", on_time(band.toy_piano), tiptoe, 16, 0.75, 0.2)
    play(song, "uke", band.uke, tiptoe, 16, 0.9, -0.25, short=0.8)
    play(song, "toy", on_time(band.toy_piano), """G4/.5 C5/.5 E5/.5 C5/.5 G5/1 -/1 | -/4 | D5/.5 E5/.5 F#5/.5 D5/.5 A5/1 -/1 | -/4 |
        G4/.5 C5/.5 E5/.5 C5/.5 G5/1 -/1 | A5/1 C6/.5 A5/.5 F5/1 -/1 | F#5/.5 A5/.5 C6/.5 A5/.5 G5/1 E5/1 | D5/.5 E5/.5 F5/.5 B4/.5 C5/1 -/1""", 24, 1.0, 0.1)
    play(song, "bottle", blow, """-/4 | -/.5 E4/.5 G4/.5 A4/.5 C#5/1 -/1 | -/4 | -/.5 D4/.5 F4/.5 G4/.5 B4/1 -/1 |
        -/3 E4/.5 G4/.5 | -/4 | -/4 | -/4""", 24, 0.9, 0.35)
    knock(song, 7 * 4 + 3, 0.8)
    for bar in (3, 11, 27):
        pickup(song, bar * 4 + 3, 0.6)
    fill(song, 15 * 4 + 1.5, 0.9)
    for bar in (17, 19, 21):
        knock(song, bar * 4 + 3, 0.6)
    # The last bar falls over, gets up and starts again.
    bass_note(song, 124, 0.9, 43)
    bass_note(song, 126, 0.9, 36)
    strum(song, 126, "C", 0.9)
    fill(song, 31 * 4 + 2.5, 0.9)
    song.add("spring", band.boing(0), 31 * 4 + 2.6, 1.0, 0.2)
    for spot, pitch in ((3, 43), (3.33, 45), (3.66, 47)):
        bass_note(song, 124 + spot, 0.33, pitch, 0.9)
    return song, desk(squeeze=-3.5, toy=-1.0, bottle=-1.0, pipe=1.5, log=1.0, bass=0.5, lid=1.0), -16.0


def lounge_bar(song, bar, quiet, wink):
    """One bar of the bossa. On a wink, everybody stops half way and waits with one eyebrow up."""
    beat = bar * 4
    until = 2 if wink else 4
    here, there, after = (song.chord_at(beat + step) for step in (0, 2, 4))
    root, tones = chord(here)
    fifth = low(root if "b13" in here else tones[2], 33)
    goal = low(chord(after)[0])
    bass_note(song, beat, 1.4, low(root), 1.05)
    bass_note(song, beat + 1.5, 0.45, fifth, 0.7)
    if not wink:
        bass_note(song, beat + 2, 1.4, low(chord(there)[0]) if there != here else fifth, 0.95)
    bass_note(song, beat + 3.5, 0.45, goal if bar % 4 != 3 else goal + (1 if goal < 44 else -1), 0.75)
    hits = ((0, 1, 2.5), (0.5, 1.5, 3), (0, 1.5, 2.5, 3.5), (1, 2.5))[(0, 1, 0, 1, 0, 1, 2, 3)[bar % 8]]
    for spot in (spot for spot in hits if spot < until):
        strum(song, beat + spot, song.chord_at(beat + spot), quiet if spot % 1 == 0 else 0.8 * quiet, voice=band.nylon,
            stem="nylon", side=-0.3, middle=63, seconds=0.42)
    for spot in (spot for spot in ((0, 1.5, 3) if bar % 2 == 0 else (1, 2.5)) if spot < until):
        song.add("block", band.block(760, song.take()), beat + spot, 0.7, 0.4, 0.003)
    for spot in np.arange(0, until, 0.5):
        song.add("shaker", band.shaker(1.0, song.take(6)), beat + spot, 1.0 if spot % 2 == 1 else 0.55, 0.55, 0.004)
    for spot in (spot for spot in (0, 1.5, 2, 3.5) if bar >= 4 and spot < until):
        song.add("stomp", band.stomp(song.take(4)), beat + spot, 1.0 if spot % 2 == 0 else 0.5, 0, 0.003)
    if bar % 8 == 7:
        song.add("lid", band.sweep(1.1, 0), beat + 2, 1.0, 0.3)
    if wink:
        knock(song, beat + 2.5, 1.2)


def play_2():
    """The same tune in sunglasses: a sneaky bossa for a lounge on a space station."""
    sly = "Am9 | Am9 | Dm9 | Dm9 | Bm7b5 | E7b9 | Am9 | E7b9"
    chords = f"""{sly} | {sly} | Fmaj7 | Fm6 | Cmaj7 | A7b13 | Dm7 | G7 | Cmaj7 | E7b9 | {sly} |
        Am6 | Am6 | F7 | E7 | Am6 | D7 | Bm7b5 E7 | Am6 E7b9"""
    song = Song(104, 40, chords, swing=0.52, seed=31)
    for bar in range(40):
        lounge_bar(song, bar, quiet=0.75 if 32 <= bar < 38 else 1.0, wink=bar in (23, 31))
    ring = on_time(band.vibes)
    play(song, "vibes", ring, """-/2 E5/.5 G5/.5 B5/1 | -/4 | -/2 F5/.5 A5/.5 C6/1 | -/4 | D5/1.5 F5/.5 A5/2 | B4/1.5 D5/.5 G#5/2 | E5/3 -/1 | -/4""", 0, 0.9, 0.2)
    lead = """E4/.5 A4/.5 C5/.5 A4/.5 E5/2 | -/1 D5/.5 C5/.5 B4/.5 C5/.5 A4/1 | F4/.5 A4/.5 D5/.5 A4/.5 F5/2 | -/1 E5/.5 D5/.5 C5/.5 D5/.5 A4/1 |
        D5/1.5 B4/.5 F5/2 | E5/1.5 D5/.5 B4/1 G#4/1 | A4/3 -/1 | -/4"""
    sing(song, "theremin", "theremin", lead, 8, 1.0, 0.0, short=0.97)
    play(song, "vibes", ring, "-/3 G5/.5 E5/.5 | -/4 | -/3 A5/.5 F5/.5 | -/4 | -/4 | -/4 | -/2 E5/.5 G5/.5 B5/1 | G#5/1 F5/1 D5/2", 8, 0.7, 0.3)
    play(song, "vibes", ring, """A5/1.5 E5/.5 C5/2 | Ab5/1.5 F5/.5 D5/2 | G5/1.5 E5/.5 B4/2 | -/.5 C#5/.5 E5/.5 G5/.5 F5/1 C#5/1 |
        A5/1.5 F5/.5 C5/2 | B4/.5 D5/.5 F5/.5 A5/.5 G5/2 | E5/3 -/1 | G#4/.5 B4/.5 D5/.5 F5/.5 E5/2""", 16, 1.0, 0.1)
    cushion(song, 16, 24, middle=60)
    sing(song, "theremin", "theremin", """-/4 | -/4 | -/2 G4/.5 B4/.5 E5/1 | -/4 | -/4 | -/4 | -/2 G4/.5 B4/.5 E5/1 | -/4""", 16, 0.7, 0.0)
    sing(song, "theremin", "theremin", """E4/.5 A4/.5 C5/.5 A4/.5 E5/1.5 G5/.5 | E5/1 D5/.5 C5/.5 B4/.5 C5/.5 A4/1 | F4/.5 A4/.5 D5/.5 A4/.5 F5/1.5 A5/.5 |
        F5/1 E5/.5 D5/.5 C5/.5 D5/.5 A4/1 | B4/.5 D5/.5 F5/1 A5/2 | G#5/1.5 F5/.5 E5/1 D5/1 | C5/1 B4/1 A4/1.5 -/.5 | -/4""", 24, 1.0, 0.0, short=0.97)
    play(song, "bottle", lambda n, s, h, t: band.bottle(n, s, t), """E4/3 -/1 | G4/3 -/1 | F4/3 -/1 | A4/3 -/1 | F4/3 -/1 | G#4/3 -/1 | E4/3 -/1 | -/4""", 24, 1.0, -0.4)
    creep = """A4/.5 -/.5 C5/.5 -/.5 E5/.5 D#5/.5 E5/.5 -/.5 | -/2 F#5/.5 F5/.5 E5/.5 -/.5 | A4/.5 -/.5 C5/.5 -/.5 Eb5/.5 D5/.5 Eb5/.5 -/.5 | -/2 E5/.5 D5/.5 B4/.5 -/.5 |
        A4/.5 -/.5 C5/.5 -/.5 E5/.5 D#5/.5 E5/.5 -/.5 | F#5/.5 -/.5 D5/.5 -/.5 C5/1 -/1 | B4/.5 D5/.5 F5/1 G#4/.5 B4/.5 D5/1 | C5/1 A4/1 G#4/.5 B4/.5 D5/1"""
    play(song, "log", on_time(band.log), creep, 32, 1.0, -0.15)
    play(song, "vibes", ring, creep, 32, 0.45, 0.25, up=12)
    for bar in (33, 35, 37):
        knock(song, bar * 4 + 0.5, 0.9)
    return song, desk(theremin=1.5, vibes=1.0, log=2.0, bottle=-3.0, block=-2.0, stomp=-3.0, lid=-1.0), -16.0


def win():
    """Ta-DA! The start of the tune at a gallop. The second trumpet is late and flat, but very proud."""
    song = Song(120, 2, "C | C", seed=41, seconds=3.9)
    first, big = 0.14, 0.98
    beats = lambda seconds: seconds / song.beat
    song.swing = 0.5
    at = 0.03
    for i, pitch in enumerate((67, 72, 76, 72)):
        spot = beats(at + first * i)
        song.add("horn", band.horn(pitch, 0.10, 0.9, i % 3, 40.0, 1.2), spot, 0.85, -0.2, 0.002)
        song.add("horn", band.horn((64, 67, 72, 67)[i], 0.10, 0.8, i % 3, 60.0, 1.1), spot, 0.6, 0.3, 0.006, 0.008)
        song.add("glock", band.glock(pitch + 12, 0.8, 0), spot, 0.7, 0.35, 0.001)
        song.add("stomp", band.stomp(i), spot, 0.5, 0, 0.001)
    for when, long, top, swell in ((at + first * 4, 0.24, (79, 76, 67), 0.0), (at + big, 1.45, (84, 79, 76), 0.55)):
        spot = beats(when)
        song.add("horn", band.horn(top[0], long, 1.0, 0, 90.0, 1.25, swell), spot, 1.0, -0.25, 0)
        song.add("horn", band.horn(top[1] - 0.22, long * 0.94, 1.0, 1, 190.0, 1.25, swell), spot, 0.8, 0.45, 0, 0.045)
        song.add("horn", band.horn(top[2], long, 0.8, 2, 60.0, 1.1, swell), spot, 0.7, 0.1, 0, 0.012)
        song.add("horn", band.horn(60, long, 0.7, 1, 60.0, 1.0, swell), spot, 0.6, -0.5, 0, 0.006)
        song.add("tuba", band.horn(48, long, 0.9, 2, 90.0, 1.0, swell), spot, 1.0, 0, 0, 0.01)
        song.add("tuba", band.horn(36, long * 0.8, 0.9, 2, 90.0, 1.0, swell), spot, 0.7, 0, 0, 0.01)
        song.add("bass", band.bass(36, 0.5, 1.0, 0), spot, 1.0, 0, 0)
        song.add("stomp", band.stomp(0), spot, 1.2, 0, 0)
        song.add("clap", band.clap(0), spot, 1.0, 0.1, 0)
        for i, pitch in enumerate((60, 64, 67, 72)):
            song.add("uke", band.uke(pitch, 0.6, 1.0, i % 3), spot, 0.8, -0.3, 0, 0.012 * i)
    song.add("crash", band.crash(0), beats(at + big), 1.0, 0.25, 0)
    for i, pitch in enumerate((84, 88, 91, 96, 100, 103)):
        song.add("glock", band.glock(pitch, 0.8, 1), beats(at + big + 0.10 + 0.075 * i), 0.8, -0.4 + 0.16 * i, 0.002)
    for when, pitch, side in ((2.70, 830, -0.2), (2.90, 620, 0.25)):
        song.add("block", band.block(pitch, 0), beats(when), 1.0, side, 0)
    song.add("spring", band.boing(1), beats(3.02), 0.22, 0.2, 0)
    return song, desk(horn=6.5, tuba=2.0, glock=2.0, crash=1.0, stomp=-3.0), -13.5


def lose():
    """Shoulders up, shoulders down. Oh well, again!"""
    song = Song(120, 1, "C", seed=51, seconds=2.15)
    beats = lambda seconds: seconds / song.beat
    for when, long, pair, chime in ((0.03, 0.20, (67, 64), None), (0.30, 0.20, (69, 65), None), (0.62, 0.55, (64, 60), 1)):
        for i, pitch in enumerate(pair):
            song.add("bottle", band.bottle(pitch, long, i), beats(when), 1.0 - 0.2 * i, (-0.25, 0.25)[i], 0, 0.012 * i)
        song.add("toy", band.toy_piano(pair[0] + 12, 0.4, 0), beats(when), 0.7, 0.1, 0)
        song.add("bass", band.bass({67: 48, 69: 41, 64: 36}[pair[0]], 0.3 if not chime else 0.7, 0.7, 0), beats(when), 0.9, 0, 0)
    for i, pitch in enumerate((60, 64, 67, 69)):
        song.add("uke", band.uke(pitch, 0.9, 0.4, i % 3), beats(0.62), 0.9, -0.3, 0, 0.03 * i)
    for when, pitch, side in ((1.22, 830, -0.2), (1.40, 620, 0.25)):
        song.add("block", band.block(pitch, 1), beats(when), 0.8, side, 0)
    return song, desk(bottle=1.0, toy=-3.0, uke=0.0, block=-2.0), -17.0


TRACKS = {"menu": menu, "menu_festive": menu_festive, "play_1": play_1, "play_2": play_2, "win": win, "lose": lose}
LOOPS = ("menu", "menu_festive", "play_1", "play_2")
LEAD_IN = 0.02  # A loop starts just before its first beat, so the join falls in the quietest moment.


def make(name):
    song, settings, loud = TRACKS[name]()
    print(name, flush=True)
    sound, heard = mix(song, settings, loud, size=1.0)
    if name in LOOPS:
        sound = np.roll(sound, int(LEAD_IN * RATE), axis=0)
    else:
        fall = int(0.35 * RATE)
        sound[-fall:] *= np.cos(np.linspace(0, np.pi / 2, fall))[:, None] ** 2
    OUT.mkdir(parents=True, exist_ok=True)
    with soundfile.SoundFile(OUT / f"{name}.ogg", "w", RATE, 2, format="OGG", subtype="VORBIS", compression_level=0.4) as file:
        for start in range(0, len(sound), RATE):  # In small pieces, because one long write can crash the encoder.
            file.write(sound[start: start + RATE])
    print(f"{name}: {len(sound) / RATE:.2f} s, {loudness(sound):.1f} LUFS, peak {true_peak(sound):.1f} dB", flush=True)
    return song, sound, heard


def write(name):
    make(name)


if __name__ == "__main__":
    with ProcessPoolExecutor(4) as crew:
        list(crew.map(write, sys.argv[1:] or list(TRACKS)))
