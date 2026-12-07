# Spec: same two kernels, four languages

This file is the program. Translate it. Do not replace either kernel with a faster algorithm.

The work is single-threaded and uses only the language's standard library. No NumPy, no BLAS, no crates, no jars, no cgo, no threads, no goroutines, no SIMD intrinsics, no `unsafe`, no bit-packed sieve, no wheel, no Strassen, no cache tiling, no transposed copy of B.

## Command

```
<program> <kernel> <size> <mode>
```

- `kernel` is `sieve` or `matmul`
- `size` is a base-10 integer. It fits in a signed 64-bit integer. The harness stays under 2^31.
- `mode` is `check` or `bench`

On a bad argument, print one line to stderr and exit with status 2. On success, print only the lines below to stdout and exit 0.

`check` runs the kernel once and does not print a time.

`bench` runs the kernel 3 times and discards those results, then runs it once more and times that pass with a monotonic clock. The printed checksum is from the timed pass. The warmups are not included in `elapsed_ns`.

Clocks: Python `time.perf_counter_ns`, Java `System.nanoTime`, Go `time.Now` (monotonic) and `Sub`, Rust `std::time::Instant`.

### sieve stdout

```
count <u64>
sum <u64>
```

`bench` adds a third line:

```
elapsed_ns <u64>
```

### matmul stdout

```
checksum <decimal>
```

`bench` adds:

```
elapsed_ns <u64>
```

Print the checksum with 17 significant digits. The harness compares the value, not the spelling, and allows a relative error of 1e-6.

## Sieve

`size` is an exclusive limit. Count the primes strictly below `limit` and sum them. Both results are unsigned 64-bit integers (Java `long` is wide enough for every limit the harness uses).

```
count = 0
sum = 0
if limit < 2:
    return count, sum
mark = byte array of length limit, every byte 0
i = 2
while i < limit:
    if mark[i] == 0:
        count = count + 1
        sum = sum + i
        p = i * i          # 64-bit multiply, not 32-bit
        if p < limit:
            j = p
            while j < limit:
                mark[j] = 1
                j = j + i
    i = i + 1
return count, sum
```

Allocate `mark` inside the function so every pass, including each warmup, allocates its own array.

Known results, from this algorithm. `count` at these limits is the prime-counting function, which is how the values were checked.

| limit | count | sum |
| --- | --- | --- |
| 10 | 4 | 17 |
| 100 | 25 | 1060 |
| 1000 | 168 | 76127 |
| 1000000 | 78498 | 37550402023 |

The sum at 1000000 does not fit in a 32-bit integer. A 32-bit `i * i` also breaks marking once `i` passes 46340, so the 1000000 row fails if the multiply is 32-bit.

## Matrix multiply

`size` is N. Build two N by N matrices of `f64` (Java `double`) with one linear congruential generator, then the sum of the product.

```
MOD = 2147483648          # 2^31
state = 1                 # 64-bit integer

next_unit():
    state = (1103515245 * state + 12345) mod MOD
    return state

next_value():             # f64
    return f64(next_unit() mod 1000) / 10.0
```

The multiply `1103515245 * state + 12345` fits in a signed 64-bit integer before the modulo, because `state` is always smaller than `MOD`. Do the modulo on that integer. Then `state mod 1000` is an integer from 0 to 999, converted to `f64`, then divided by 10.0. Values are 0.0, 0.1, ..., 99.9.

Fill a flat row-major array A of length N*N by calling `next_value` N*N times. Then fill B the same way, continuing the same `state`. Do not reset `state` between A and B.

```
checksum = 0.0
for i in 0 .. N-1:
    for j in 0 .. N-1:
        acc = 0.0
        for k in 0 .. N-1:
            acc = acc + A[i*N + k] * B[k*N + j]
        checksum = checksum + acc
return checksum
```

Allocate A and B inside the function. Do not store C. The inner expression is one multiply and one add, in that loop order.

N = 1 trace, so a wrong generator fails fast:

- first `next_unit` returns 1103527590, so A[0] = 59.0
- second returns 377401575, so B[0] = 57.5
- checksum = 3392.5

| N | checksum |
| --- | --- |
| 1 | 3392.5 |
| 2 | 24671.739999999998 |
| 3 | 93184.32 |

## Files

One language per directory. Nothing else.

- `python/main.py`. Imports allowed: `sys`, `time`.
- `java/Main.java`. Public class `Main`, no package. No imports required. `java.lang` only if an import is written.
- `go/go.mod` and `go/main.go`. Module name `compute`, `go 1.27`, no `require` block. Imports allowed: `fmt`, `os`, `strconv`, `time`.
- `rust/Cargo.toml` and `rust/src/main.rs`. Package name `compute`, edition 2024, empty `[dependencies]`. `std` only.

`Cargo.lock` may exist because Cargo writes it. Do not add a dependency to make that happen.

## Measured sizes

The pilot on this machine picked the sizes whose one Python pass landed between 15 and 30 seconds. `sizes.env` records them, and the timed runs use these:

- sieve limit `300000000` (one Python pass was 17.8 seconds in the pilot)
- matmul N `800` (one Python pass was 24.3 seconds in the pilot)
