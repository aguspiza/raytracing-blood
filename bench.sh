#!/usr/bin/env bash
# This port against raytracing-nim (branch optimized), raytracing-goose and
# raytracing-rust on the same Windows machine: render time, peak memory, clean
# build time (medians of 5 interleaved runs) and binary size. Fails if an image
# differs. Prints two Markdown tables.
# Usage: bench.sh NIM_DIR GOOSE_DIR RUST_DIR. Needs blood, nim, goose, cargo,
# python and MinGW gcc.
set -euo pipefail
nimdir=$(cd "$1" && pwd) goosedir=$(cd "$2" && pwd) rustdir=$(cd "$3" && pwd)
cd "$(dirname "$0")"
here=$PWD
work=$(cygpath -m "$(mktemp -d)")
# Win64: gcc's 32-byte AVX stack spills need unaligned moves
win=-Wa,-muse-unaligned-vector-move

# each builds $work/LANG.exe, with all its caches in $work/cache
build_blood() {
  BLOOD_CACHE_DIR="$work/cache" BLOOD_CPU=native blood build ray.main -o "$work/blood.exe"
}
build_nim() {
  (cd "$nimdir" && nim c --hints:off --nimcache:"$work/cache" --passC:$win -o:"$work/nim.exe" main.nim)
}
build_goose() {
  (cd "$goosedir" && goose -O2 --standalone -o "$work/cache/main.c" main.goose &&
    gcc -O3 -march=native $win "$work/cache/main.c" -o "$work/goose.exe" -lm -pthread)
}
build_rust() {
  (cd "$rustdir" && CARGO_TARGET_DIR="$work/cache" RUSTFLAGS="-C target-cpu=native" cargo build --release --quiet)
  cp "$work/cache/release/ray.exe" "$work/rust.exe"
}

langs="nim goose rust blood"
median() { sort -n "$1" | sed -n 3p; }
for _ in 1 2 3 4 5; do
  for l in $langs; do
    rm -rf "$work/cache"
    mkdir "$work/cache"
    start=$(date +%s%N)
    "build_$l" >&2
    echo $((($(date +%s%N) - start) / 1000000)) >>"$work/$l.build"
  done
done
cd "$work"

# renders with $1 at $2 samples on $3 threads, and prints the milliseconds
run() {
  local cap="--threads $3"
  if [[ $1 == blood ]]; then cap=; fi
  BLOOD_THREADS=$3 python "$here/peak.py" "$1.kib" "./$1.exe" "$2" $cap |
    sed -n 's/^rendered in \([0-9]*\) ms.*/\1/p'
}
mib() { awk -v kib="$1" 'BEGIN { printf "%.1f MiB", kib / 1024 }'; }
kib() { echo "$((($(stat -c %s "$1") + 512) / 1024)) KiB"; }

cpus=$NUMBER_OF_PROCESSORS
echo "$PROCESSOR_IDENTIFIER, $cpus threads, $(blood --version), $(nim --version | sed -n 1p), $(goose --version), $(rustc --version), gcc $(gcc -dumpfullversion)"
echo
echo "| Run | Nim | Goose | Rust | Blood |"
echo "| --- | --- | --- | --- | --- |"
for args in "4 1" "16 $cpus"; do
  set -- $args
  rm -f ./*.ms ./*.kib ./*.sha
  for _ in 1 2 3 4 5; do
    for l in $langs; do
      run "$l" "$1" "$2" >>"$l.ms"
      sha256sum <ray.tga >>images.sha
    done
  done
  time="| $1 spp, $2 threads |" memory="| Peak memory, $2 threads |"
  for l in $langs; do
    time+=" $(median "$l.ms") ms |"
    memory+=" $(mib "$(median "$l.kib")") |"
  done
  echo "$time"
  echo "$memory" >>memory.md
  if [[ $(sort -u images.sha | wc -l) != 1 ]]; then echo "FAIL: the images differ"; exit 1; fi
done

built="| Clean build |" size="| Binary |" stripped="| Binary, stripped |"
for l in $langs; do
  built+=" $(median "$l.build") ms |"
  size+=" $(kib "$l.exe") |"
  strip -o "$l.stripped" "$l.exe"
  stripped+=" $(kib "$l.stripped") |"
done
echo
echo "| | Nim | Goose | Rust | Blood |"
echo "| --- | --- | --- | --- | --- |"
echo "$built"
echo "$size"
echo "$stripped"
cat memory.md
