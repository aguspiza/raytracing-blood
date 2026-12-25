# raytracing-blood

Ray tracing in a weekend in [Blood](https://github.com/anomalyco/blood) 0.0.23, on
Windows, ported from the
[`optimized`](https://github.com/aguspiza/raytracing-nim/tree/optimized) branch of
raytracing-nim. It writes the same `ray.tga` as that branch and its C, Goose, Zig
and Rust ports, byte for byte (checked at 1 and 4 samples per pixel).

```
blood build ray.main -o ray.exe
./ray.exe [samples] [ppm]      # default 64 -> ray.tga; ppm also writes ray.ppm
./test.sh                      # unit tests and the sha256 of ray.tga
./bench.sh ../raytracing-nim ../raytracing-goose ../raytracing-rust   # Nim on branch optimized
```

`BLOOD_THREADS=n` caps the worker threads; it replaces Nim's `--threads n`.
Set `BLOOD_CPU=native` when building for this machine only, as the scripts do.

Written without a local Blood compiler: GitHub Actions installs Blood on
`windows-latest`, runs the tests and benchmarks it against Nim, Goose and Rust.

## What changes from Nim

- No operator overloading: `a + b * k` on vectors is `a.add(b.scale(k))`.
- Materials are an enum with data, not an object with a `kind` field.
- `par_for_chunks_mut` gives each thread one image row to write in place, instead
  of worker threads that send rows back on a channel.
- Integer overflow traps, so the hash is marked `@overflow(wrap)`.

As in Nim, `in_sphere` and `in_disk` accept points *outside* the unit ball. The
book does the opposite; changing it would change the image.

## Timing

GitHub Actions `windows-latest`, 4 threads. All four programs write the same image,
run interleaved on the same runner, and report their own render time; median of 5.
Every compiler targets the runner's CPU. Nim is the `optimized` branch;
[Goose](https://github.com/aguspiza/raytracing-goose) and Nim go through MinGW gcc
15.2, Blood and [Rust](https://github.com/aguspiza/raytracing-rust) through LLVM.

| CPU | Run | Nim | Goose | Rust | Blood |
| --- | --- | --- | --- | --- | --- |
| AMD family 25 model 17 | 4 spp, 1 thread | 2482 ms | 1719 ms | 1805 ms | 1848 ms |
| | 16 spp, 4 threads | 4198 ms | 3031 ms | 3050 ms | 3079 ms |
| AMD family 25 model 1 | 4 spp, 1 thread | 2393 ms | 2148 ms | 2313 ms | 2358 ms |
| | 16 spp, 4 threads | 4045 ms | 3722 ms | 4020 ms | 4169 ms |

Blood takes 1 to 2% longer than Rust on the first CPU and 2 to 4% longer on the
second, and 2 to 12% longer than Goose. Against Nim it depends on the CPU: from 27%
less time to 3% more. Versions: Blood 0.0.23, Goose 2026.6, Rust 1.100.1, and Nim
2.4.2 on the first CPU and 2.2.16 on the second.

Nim 2.2.10 is not usable here: about one run in ten crashed, because its allocator
writes to the heap of a worker thread that has already exited. Nim 2.2.12 fixed it.

The first version of this port took 2.7 to 3.1 times as long as Nim. It indexed the
`Vec`s of the scene directly in the hit test's first pass. Passing them as slices,
with one `assert` that all lengths are equal before the loop, is the only difference.
The likely reason is that LLVM can then drop the bounds checks and vectorize the
loop; the machine code was not inspected.
