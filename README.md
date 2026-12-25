# raytracing-blood

Ray tracing in a weekend in [Blood](https://github.com/anomalyco/blood) 0.0.23,
ported from the [`optimized`](https://github.com/aguspiza/raytracing-nim/tree/optimized)
branch of raytracing-nim. The target is the same `ray.tga`, byte for byte.

```
blood build ray.main -o ray.exe
./ray.exe [samples] [ppm]   # default 64 -> ray.tga; ppm also writes ray.ppm
./test.sh                   # unit tests and the sha256 of ray.tga
./bench.sh ../raytracing-nim   # against Nim, branch optimized checked out
```

`BLOOD_THREADS=n` caps the worker threads; it replaces Nim's `--threads n`.

GitHub Actions builds, tests and benchmarks it on Windows. Status: written
without a local Blood compiler, not built yet.
