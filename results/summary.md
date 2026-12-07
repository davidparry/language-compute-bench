# Results

Measured on an Apple M4 Max, 16 cores, 128 GB, on 2026-12-07.

| Toolchain | What ran |
| --- | --- |
| Python | 3.15.2 from python.org, the ordinary installer. The GIL was on. `sys._jit.is_enabled()` was false. |
| Java | Eclipse Temurin 27.0.1.1+4 |
| Go | go1.27.4 darwin/arm64 |
| Rust | rustc 1.100.1, release build |

Steady-state seconds are the median of nine process runs. The first of ten runs is discarded. Each process warms the kernel three times, then times one pass with a monotonic clock. Wall seconds and peak memory are the median of `/usr/bin/time -l` around the whole process, so startup is included there and nowhere in the steady-state column. Ratios use Rust as 1.

The four programs printed the same sieve result at limit 300000000: count 16252325, sum 2367646772295462. The matrix checksums agreed within a relative tolerance of 1e-6. Rust calls `std::hint::black_box` around each pass so the release compiler keeps the warmup. The loops inside the pass are the ones in [SPEC.md](../SPEC.md).

## Sieve, limit 300000000

| Language | Steady-state seconds | vs Rust | Process wall seconds | Peak memory MB |
| --- | --- | --- | --- | --- |
| Java | 1.191 | 1.06 | 4.790 | 1199.2 |
| Go | 1.114 | 0.99 | 4.460 | 579.6 |
| Rust | 1.122 | 1.00 | 4.510 | 288.1 |
| Python | 17.844 | 15.90 | 71.680 | 301.3 |

Lowest sieve median: Go, under 1% ahead of Rust.

## Matrix multiply, N = 800

| Language | Steady-state seconds | vs Rust | Process wall seconds | Peak memory MB |
| --- | --- | --- | --- | --- |
| Java | 0.327 | 0.97 | 1.420 | 73.0 |
| Go | 0.425 | 1.26 | 1.700 | 20.6 |
| Rust | 0.337 | 1.00 | 1.340 | 11.8 |
| Python | 21.674 | 64.39 | 86.680 | 90.9 |

Lowest multiply median: Java, about 3% ahead of Rust.
