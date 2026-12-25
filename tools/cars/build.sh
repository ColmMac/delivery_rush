#!/usr/bin/env bash
# Builds every car (four Blenders side by side), fits the body kits to them, and packs both for the game.
# BLENDER can name the program if it is not on PATH.
set -euo pipefail
cd "$(dirname "$0")/../.."
blender=${BLENDER:-blender}
mkdir -p build/cars build/parts
rm -f build/cars/cars-*.json
ids=($(grep -oE '^car\("[A-Za-z0-9]+' tools/cars/specs.py | cut -d'"' -f2))
run() { "$blender" -b --factory-startup --python-exit-code 1 -P "$@" > "$log" 2>&1 || { tail -20 "$log"; return 1; }; }
pids=()
for part in 0 1 2 3; do
	list=""
	for i in "${!ids[@]}"; do [ $((i % 4)) = $part ] && list="$list,${ids[$i]}"; done
	log=build/cars-$part.log run tools/cars/build.py -- --only "${list#,}" --out build/cars &
	pids+=($!)
done
for pid in "${pids[@]}"; do wait "$pid"; done
log=build/cars-join.log run tools/cars/build.py -- --join --out build/cars
log=build/parts.log run tools/parts/build.py --
grep -h "tris," build/cars-[0-3].log
lune run tools/cars/bake
lune run tools/cars/roofs
lune run tools/parts/bake
stylua src/shared/VehicleGeometry.luau src/shared/KitFits.luau src/shared/RoofSpots.luau
