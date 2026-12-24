"""Usage: python3 sim/report.py NAME... Sums up the games played by run.sh."""
import glob
import sys
from pathlib import Path

HERE = Path(__file__).parent
for name in sys.argv[1:]:
    for player, label in (("0", "random"), ("1", "aiming")):
        lines = [l.strip() for f in glob.glob(f"{HERE}/out/{name}.{player}.*") for l in open(f)]
        runs = [l.split("|")[1:] for l in lines if l.startswith("R|")]
        taps = [list(map(float, l.split("|")[1:])) for l in lines if l.startswith("T|")]
        low = [t for t in taps if t[0] < 1.6]
        def pct(some, all_):
            return f"{100 * len(some) / max(1, len(all_)):3.0f}%"
        print(f"{name:12}{label:7} n{len(runs)} win {pct([r for r in runs if r[0] == '1'], runs)}"
              f" | core rose >15cm: all {pct([t for t in taps if t[1] - t[0] > .15], taps)}, last 1.6 m {pct([t for t in low if t[1] - t[0] > .15], low)}"
              f" | low taps that win {pct([t for t in low if t[3]], low)} | moved <15cm {pct([t for t in taps if t[2] < .15 and not t[3]], taps)}"
              f" | errors {sum('SCRIPT ERROR' in l for l in lines)}")
