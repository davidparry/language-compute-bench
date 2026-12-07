# language-compute-bench

The same two CPU kernels in Python, Java, Go, and Rust. No third-party dependencies, no threads, and the same algorithm in each directory. Grok 4.7 High wrote the four programs from [SPEC.md](SPEC.md). This harness times them.

The kernels are a sieve (count and sum of primes below a limit) and a triple-loop `f64` matrix multiply filled by a fixed linear congruential generator. Fibonacci is not the score: a recursive one measures call overhead, a short integer loop disappears under optimization, and a big-integer one is not the same work in Rust without a crate.

## Toolchains

The run that produced [results/summary.md](results/summary.md) used:

- Python 3.15.2, the ordinary python.org installer. The GIL is on. This is not a source build and not the free-threaded interpreter. The machine's default `python3` stays 3.12.12; the harness calls 3.15.2 by path.
- Eclipse Temurin JDK 27.0.1.1
- Go 1.27.4
- Rust 1.100.1, release build

Override the paths if yours live somewhere else:

```
PYTHON=/path/to/python3 JAVA_HOME=/path/to/jdk ./run.sh check
```

`JAVA_HOME` is the JDK home (the directory that contains `bin/java`). The system Java is left alone.

## Run

```
./run.sh build
./run.sh check
./run.sh pilot
./run.sh measure
```

`check` compares each program with the known small results in the spec, then checks that all four agree on the measured sizes. `pilot` picks a size whose single Python pass takes about 15 to 30 seconds and writes `sizes.env`. `measure` builds, checks, and records ten process runs of each language. The first run is discarded. The median of the other nine is the score. Steady-state time is the program's own monotonic clock around one pass after three warmups. Wall time and peak memory come from `/usr/bin/time -l` around the whole process, so JVM startup stays visible.
