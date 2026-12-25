#!/usr/bin/env bash
# Render time of this port against raytracing-nim (branch optimized) on the same
# Windows machine, median of 3 interleaved runs. Prints a Markdown table.
# Usage: bench.sh NIM_DIR. Needs blood, nim and MinGW gcc.
set -euo pipefail
nimdir=$(cd "$1" && pwd)
cd "$(dirname "$0")"
work=$(mktemp -d)
BLOOD_CPU=native blood build ray.main -o ray.exe
cp ray.exe "$work/blood.exe"
# Win64: gcc's 32-byte AVX stack spills need unaligned moves
(cd "$nimdir" && nim c --hints:off --passC:-Wa,-muse-unaligned-vector-move -o:ray.exe main.nim)
cp "$nimdir/ray.exe" "$work/nim.exe"
cd "$work"

median() { sort -n "$1" | sed -n 2p; }
run() { "$@" | sed -n 's/^rendered in \([0-9]*\) ms.*/\1/p'; }

cpus=$NUMBER_OF_PROCESSORS
echo "$PROCESSOR_IDENTIFIER, $cpus threads, $(blood --version), $(nim --version | sed -n 1p)"
echo
echo "| Run | Nim | Blood | Blood vs Nim |"
echo "| --- | --- | --- | --- |"
for args in "4 1" "4 $cpus" "64 $cpus"; do
  set -- $args
  rm -f nim.ms blood.ms
  for _ in 1 2 3; do
    run ./nim.exe "$1" --threads "$2" >>nim.ms
    BLOOD_THREADS=$2 run ./blood.exe "$1" >>blood.ms
  done
  n=$(median nim.ms) b=$(median blood.ms)
  echo "| $1 spp, $2 threads | $n ms | $b ms | $(awk "BEGIN{printf \"%.2f\", $b/$n}")x |"
done
