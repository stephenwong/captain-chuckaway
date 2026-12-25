#!/bin/bash
# Plays 160 practice piles with each player, then sums them up. TAPS, LAYERS and BEAM are passed on.
cd "$(dirname "$0")/.." || exit 1
out=$(mktemp -d)
for setup in ${SETUPS:-core:0 core:1 lowest:1 treasure:1 random:1}; do
  for seed in 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26; do
    PLAYER=${setup%:*} TREASURE=${setup#*:} SEED=$seed RUNS=10 timeout 500 godot --headless --fixed-fps 60 \
      --path . -s tools/simulate.gd > "$out/$setup.$seed" 2>&1 &
  done 2>/dev/null; wait
  cat "$out/$setup."* | awk -F'|' -v name="$setup" '
    /SCRIPT ERROR/ { errors++ }
    /^R/ { n++; won += $2; saved += $3; both += $2 && $3; cores += $4 == "core"; golds += $4 == "treasure"; taps += $5; low += $6; hung += $7; flushed += $8 }
    END { d = n ? n : 1; printf "%-11s %d games: core out %d%%, treasure %d%%, both %d%%, flushed %d%%, first out core %d%% treasure %d%%, taps %.1f, both stuck at hatch %.1f%%, unfinished %d, errors %d\n",
      name, n, 100*won/d, 100*saved/d, 100*both/d, 100*flushed/d, 100*cores/d, 100*golds/d, taps/d, 100*low/d, hung, errors }'
done
rm -r "$out"
