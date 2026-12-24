#!/bin/bash
# Plays 48 practice piles with a random player and an aiming player, then sums them up.
cd "$(dirname "$0")/.." || exit 1
out=$(mktemp -d)
for smart in 0 1; do for seed in 11 12 13 14 15 16 17 18; do
  SMART=$smart SEED=$seed RUNS=6 timeout 500 godot --headless --fixed-fps 60 --path . \
    -s tools/simulate.gd > "$out/$smart.$seed" 2>&1 &
done; done; wait
for smart in 0 1; do
  cat "$out/$smart."* | awk -F'|' -v smart=$smart '
    /SCRIPT ERROR/ { errors++ }
    /^R/ { games++; won += $2; if ($4 >= 3) chains++; if ($4 > best) best = $4 }
    END { printf "%s player: %d games, %d%% won, %d with a chain of 3 or more, best chain x%d, %d errors\n",
      smart ? "Aiming" : "Random", games, 100 * won / (games ? games : 1), chains, best, errors }'
done
rm -r "$out"
