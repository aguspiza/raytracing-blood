#!/usr/bin/env bash
# Render time of this port against raytracing-nim (branch optimized),
# raytracing-goose and raytracing-rust on the same Windows machine: median of 5
# interleaved runs. Fails if an image differs. Prints a Markdown table.
# Usage: bench.sh NIM_DIR GOOSE_DIR RUST_DIR. Needs blood, nim, goose, cargo and
# MinGW gcc.
set -euo pipefail
nimdir=$(cd "$1" && pwd) goosedir=$(cd "$2" && pwd) rustdir=$(cd "$3" && pwd)
cd "$(dirname "$0")"
work=$(mktemp -d)
# Win64: gcc's 32-byte AVX stack spills need unaligned moves
win=-Wa,-muse-unaligned-vector-move
BLOOD_CPU=native blood build ray.main -o ray.exe
cp ray.exe "$work/blood.exe"
(cd "$nimdir" && nim c --hints:off --passC:$win -o:ray.exe main.nim)
cp "$nimdir/ray.exe" "$work/nim.exe"
(cd "$goosedir" && goose -O2 --standalone -o main.c main.goose &&
  gcc -O3 -march=native $win main.c -o "$work/goose.exe" -lm -pthread)
(cd "$rustdir" && RUSTFLAGS="-C target-cpu=native" cargo build --release --quiet)
cp "$rustdir/target/release/ray.exe" "$work/rust.exe"
cd "$work"

langs="nim goose rust blood"
median() { sort -n "$1" | sed -n 3p; }
# renders with $1 at $2 samples on $3 threads, and prints the milliseconds
run() {
  local cap="--threads $3"
  if [[ $1 == blood ]]; then cap=; fi
  BLOOD_THREADS=$3 ./"$1.exe" "$2" $cap | sed -n 's/^rendered in \([0-9]*\) ms.*/\1/p'
}

cpus=$NUMBER_OF_PROCESSORS
echo "$PROCESSOR_IDENTIFIER, $cpus threads, $(blood --version), $(nim --version | sed -n 1p), $(goose --version), $(rustc --version), gcc $(gcc -dumpfullversion)"
echo
echo "| Run | Nim | Goose | Rust | Blood |"
echo "| --- | --- | --- | --- | --- |"
for args in "4 1" "16 $cpus"; do
  set -- $args
  rm -f ./*.ms ./*.sha
  for _ in 1 2 3 4 5; do
    for l in $langs; do
      run "$l" "$1" "$2" >>"$l.ms"
      sha256sum <ray.tga >>images.sha
    done
  done
  row="| $1 spp, $2 threads |"
  for l in $langs; do row+=" $(median "$l.ms") ms |"; done
  echo "$row"
  if [[ $(sort -u images.sha | wc -l) != 1 ]]; then echo "FAIL: the images differ"; exit 1; fi
done
