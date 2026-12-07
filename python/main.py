import sys
import time


def sieve(limit):
    count = 0
    prime_sum = 0
    if limit < 2:
        return count, prime_sum
    mark = bytearray(limit)
    i = 2
    while i < limit:
        if mark[i] == 0:
            count = count + 1
            prime_sum = prime_sum + i
            p = i * i
            if p < limit:
                j = p
                while j < limit:
                    mark[j] = 1
                    j = j + i
        i = i + 1
    return count, prime_sum


def matmul(n):
    mod = 2147483648
    state = 1

    def next_unit():
        nonlocal state
        state = (1103515245 * state + 12345) % mod
        return state

    def next_value():
        return float(next_unit() % 1000) / 10.0

    cells = n * n
    a = [next_value() for _ in range(cells)]
    b = [next_value() for _ in range(cells)]

    checksum = 0.0
    for i in range(n):
        for j in range(n):
            acc = 0.0
            for k in range(n):
                acc = acc + a[i * n + k] * b[k * n + j]
            checksum = checksum + acc
    return checksum


def parse_i64(text):
    if text == "" or text == "-":
        return None
    start = 1 if text[0] == "-" else 0
    if start == len(text):
        return None
    i = start
    while i < len(text):
        c = text[i]
        if c < "0" or c > "9":
            return None
        i = i + 1
    value = int(text, 10)
    if value < -9223372036854775808 or value > 9223372036854775807:
        return None
    return value


def reject():
    print("bad argument", file=sys.stderr)
    sys.exit(2)


def main():
    if len(sys.argv) != 4:
        reject()
    kernel = sys.argv[1]
    size = parse_i64(sys.argv[2])
    mode = sys.argv[3]
    if size is None or (kernel != "sieve" and kernel != "matmul"):
        reject()
    if mode != "check" and mode != "bench":
        reject()

    def once():
        if kernel == "sieve":
            return sieve(size)
        return matmul(size)

    if mode == "bench":
        once()
        once()
        once()
        started = time.perf_counter_ns()
        result = once()
        elapsed = time.perf_counter_ns() - started
    else:
        result = once()
        elapsed = None

    if kernel == "sieve":
        count, prime_sum = result
        print("count " + str(count))
        print("sum " + str(prime_sum))
    else:
        print("checksum " + format(result, ".17g"))
    if elapsed is not None:
        print("elapsed_ns " + str(elapsed))


if __name__ == "__main__":
    main()
