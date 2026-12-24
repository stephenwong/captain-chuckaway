#!/bin/bash
# sim/run.sh NAME: plays 48 games for each player with the exported settings.
cd "$(dirname "$0")/.."
rm -f "sim/out/$1."*
for m in 0 1; do for s in 11 12 13 14 15 16 17 18; do
  SMART=$m SEED=$s RUNS=6 timeout 500 godot --headless --fixed-fps 60 --path . -s sim/play.gd > "sim/out/$1.$m.$s" 2>&1 &
done; done; wait
