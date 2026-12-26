# raytracing-blood

Ray tracing in a weekend in [Blood](https://github.com/anomalyco/blood) 0.0.23, on
Windows, ported from the
[`optimized`](https://github.com/aguspiza/raytracing-nim/tree/optimized) branch of
raytracing-nim. It writes the same `ray.tga` as that branch and its C, Goose, Zig
and Rust ports, byte for byte (checked at 1 and 4 samples per pixel).

```
blood build ray.main -o ray.exe
./ray.exe [samples] [ppm]      # default 64 -> ray.tga; ppm also writes ray.ppm
./test.sh                      # lint, unit tests and the sha256 of ray.tga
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
| AMD family 25 model 1 | 4 spp, 1 thread | 2393 ms | 2148 ms | 2313 ms | 2358 ms |
| | 16 spp, 4 threads | 4045 ms | 3722 ms | 4020 ms | 4169 ms |
| AMD family 26 model 2 | 4 spp, 1 thread | 1673 ms | 1572 ms | 1276 ms | 1347 ms |
| | 16 spp, 4 threads | 2774 ms | 2426 ms | 1985 ms | 2115 ms |

Versions: Blood 0.0.23, Nim 2.2.16, Goose 2026.6, Rust 1.100.1. Blood takes 2 to 6%
longer than Rust on both CPUs. Against the two that go through gcc it depends on the
CPU: from 14% less time than Goose to 12% more, and from 24% less than Nim to 3% more.

Do not use Nim 2.2.10 for the `optimized` branch: 29 of 273 runs crashed on a Ryzen 7
5700U, because its allocator writes to the heap of a worker thread that has already
exited. The fix is in Nim 2.2.12 and later; 2.2.16 ran 187 times without a crash.

### One assert, 3.7 times faster

The first version of this port took 2.7 to 3.1 times as long as Nim (2.2.10). Its hit
test indexed the `Vec`s of the scene directly in the first pass. The only change since
is to pass them as slices, with one `assert` before the loop that all lengths are
equal. Both versions disassembled, built for `x86-64-v3`:

- Before: one sphere per iteration, with scalar instructions, and array lengths
  reloaded and compared inside the loop.
- After: 8 spheres per iteration with AVX (`vsubps`, `vmulps` and `vaddps` on `ymm`
  registers) and no bounds checks in the loop.

On the same runner (Intel, 2 spp, 1 thread, one run each) that took the render from
5191 to 1423 ms.

## Build time, binary size and memory

Same setup as above, on an Intel runner (family 6 model 207, 4 threads), from
`bench.sh`. The best of each row is in bold.

| | Nim | Goose | Rust | Blood |
| --- | --- | --- | --- | --- |
| Clean release build | 4003 ms | **1633 ms** | 2816 ms | 5786 ms |
| Binary | 265 KiB | **107 KiB** | 167 KiB | 464 KiB |
| Binary, stripped | 155 KiB | **45 KiB** | 167 KiB | 464 KiB |
| Peak memory, 4 spp, 1 thread | 13.1 MiB | 8.8 MiB | **8.4 MiB** | 8.6 MiB |
| Peak memory, 16 spp, 4 threads | 13.3 MiB | 8.9 MiB | **8.4 MiB** | 8.8 MiB |

- Build time is the median of 5 interleaved builds, each with empty caches. Blood and
  Rust use the compiled standard library that ships with them. Goose and Nim include
  the gcc step. Rust builds with fat LTO and one codegen unit.
- Binary size leaves out any DLLs the program loads.
- Peak memory is the peak working set of the render, median of 5 runs.
