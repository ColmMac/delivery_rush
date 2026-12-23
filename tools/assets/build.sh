#!/usr/bin/env bash
# Rebuilds the whole map: town plan, terrain, then the packed models. About 20 seconds.
# Set BLENDER if Blender is not at the usual Windows path.
set -euo pipefail
cd "$(dirname "$0")/../.."
python tools/assets/build_data.py
"${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.3/blender.exe}" -b --factory-startup -P tools/assets/terrain.py
lune run tools/assets/bake
stylua src/shared/CityData.luau
rojo build -o "${1:-build/DeliveryRush.rbxl}"
