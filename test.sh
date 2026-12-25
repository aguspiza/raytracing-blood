#!/usr/bin/env bash
# Lint and unit tests, then checks that ray.tga is byte-identical to the image
# raytracing-nim (branch optimized) and the other ports write, at 1 and 4
# samples per pixel, on 1 thread and on all.
set -euo pipefail
cd "$(dirname "$0")"
blood check
blood lint
blood test
BLOOD_CPU=native blood build ray.main -o ray.exe

expect() {
  local got
  got=$(sha256sum ray.tga | cut -d' ' -f1)
  if [[ $got == "$1" ]]; then echo "ok   $2"; else echo "FAIL $2 ($got)"; fail=1; fi
}

fail=0
BLOOD_THREADS=1 ./ray.exe 1
expect b5fac3add377b40d3be30b5faf42446996ad6ff0e6438455323400c991cae5fe "1 spp, 1 thread"
./ray.exe 4
expect 0ebc7bc784ecd46fd0034b1fb26c51fc1842aa085eab967d6a8e06fef7d37f00 "4 spp, all threads"
exit $fail
