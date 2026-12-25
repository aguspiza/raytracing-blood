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
./bench.sh ../raytracing-nim   # against Nim, with branch optimized checked out
```

`BLOOD_THREADS=n` caps the worker threads; it replaces Nim's `--threads n`.
Set `BLOOD_CPU=native` when building for this machine only, as the scripts do.

Written without a local Blood compiler: GitHub Actions installs Blood on
`windows-latest`, runs the tests and benchmarks it against Nim.

## What changes from Nim

- No operator overloading: `a + b * k` on vectors is `a.add(b.scale(k))`.
- Materials are an enum with data, not an object with a `kind` field.
- `par_for_chunks_mut` gives each thread one image row to write in place, instead
  of worker threads that send rows back on a channel.
- Integer overflow traps, so the hash is marked `@overflow(wrap)`.

As in Nim, `in_sphere` and `in_disk` accept points *outside* the unit ball. The
book does the opposite; changing it would change the image.

## Timing

GitHub Actions `windows-latest` (AMD EPYC, 4 threads), Nim 2.2.10 with MinGW gcc
and `-march=native`, Blood with `BLOOD_CPU=native`. Median of 3 interleaved runs of
the time each program reports for the render.

| Run | Nim | Blood | Blood vs Nim |
| --- | --- | --- | --- |
| 4 spp, 1 thread | 2477 ms | 1845 ms | 0.74x |
| 4 spp, 4 threads | 1129 ms | 780 ms | 0.69x |
| 64 spp, 4 threads | 16786 ms | 12901 ms | 0.77x |

The first version took 2.7 to 3.1 times as long as Nim. It indexed the `Vec`s of the
scene directly in the hit test's first pass. Passing them as slices, with one
`assert` that all lengths are equal before the loop, is the only difference. The
likely reason is that LLVM can then drop the bounds checks and vectorize the loop;
the machine code was not inspected. The runners' CPU varies between runs, so
compare the ratios, not the times.
