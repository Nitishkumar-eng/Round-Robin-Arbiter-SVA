#!/usr/bin/env bash
set -euo pipefail
mkdir -p build/timing
lib=build/cells.lib
url=https://raw.githubusercontent.com/The-OpenROAD-Project/OpenROAD/master/test/Nangate45/Nangate45_typ.lib
if [[ ! -s $lib ]]; then
    curl -fsSL --retry 3 "$url" -o "$lib.tmp"
    mv "$lib.tmp" "$lib"
fi
echo "2efd0b32eb580e4e60e72fc0575bb3bc69aac907c91d908442e4ae6d7fe55895  $lib" | sha256sum -c -
yosys -V
yosys-abc -c version
sta -version
for n in 4 8 16 32 64 128; do
    bash timing/map.sh "$n"
done
python3 timing/summary.py
