package main

import (
	"fmt"
	"os"
	"strconv"
	"time"
)

func main() {
	if len(os.Args) != 4 {
		fail("usage: compute <sieve|matmul> <size> <check|bench>")
	}
	kernel := os.Args[1]
	size, err := strconv.ParseInt(os.Args[2], 10, 64)
	if err != nil {
		fail("size must be a base-10 integer")
	}
	mode := os.Args[3]
	if kernel != "sieve" && kernel != "matmul" {
		fail("kernel must be sieve or matmul")
	}
	if mode != "check" && mode != "bench" {
		fail("mode must be check or bench")
	}

	if kernel == "sieve" {
		runSieve(size, mode)
		return
	}
	runMatmul(size, mode)
}

func fail(msg string) {
	fmt.Fprintln(os.Stderr, msg)
	os.Exit(2)
}

func sieve(limit int64) (count uint64, sum uint64) {
	if limit < 2 {
		return 0, 0
	}
	mark := make([]byte, limit)
	for i := int64(2); i < limit; i++ {
		if mark[i] == 0 {
			count++
			sum += uint64(i)
			p := uint64(i) * uint64(i)
			if p < uint64(limit) {
				for j := p; j < uint64(limit); j += uint64(i) {
					mark[j] = 1
				}
			}
		}
	}
	return count, sum
}

func runSieve(limit int64, mode string) {
	if mode == "bench" {
		for pass := 0; pass < 3; pass++ {
			sieve(limit)
		}
		start := time.Now()
		count, sum := sieve(limit)
		elapsed := time.Now().Sub(start)
		fmt.Printf("count %d\n", count)
		fmt.Printf("sum %d\n", sum)
		fmt.Printf("elapsed_ns %d\n", elapsed.Nanoseconds())
		return
	}
	count, sum := sieve(limit)
	fmt.Printf("count %d\n", count)
	fmt.Printf("sum %d\n", sum)
}

func matmul(n int64) float64 {
	const mod uint64 = 2147483648
	state := uint64(1)
	nextValue := func() float64 {
		state = (1103515245*state + 12345) % mod
		return float64(state%1000) / 10.0
	}
	cells := n * n
	a := make([]float64, cells)
	b := make([]float64, cells)
	for i := int64(0); i < cells; i++ {
		a[i] = nextValue()
	}
	for i := int64(0); i < cells; i++ {
		b[i] = nextValue()
	}
	checksum := 0.0
	for i := int64(0); i < n; i++ {
		for j := int64(0); j < n; j++ {
			acc := 0.0
			for k := int64(0); k < n; k++ {
				acc = acc + a[i*n+k]*b[k*n+j]
			}
			checksum = checksum + acc
		}
	}
	return checksum
}

func runMatmul(n int64, mode string) {
	var checksum float64
	if mode == "bench" {
		for pass := 0; pass < 3; pass++ {
			matmul(n)
		}
		start := time.Now()
		checksum = matmul(n)
		elapsed := time.Now().Sub(start)
		fmt.Printf("checksum %s\n", strconv.FormatFloat(checksum, 'g', 17, 64))
		fmt.Printf("elapsed_ns %d\n", elapsed.Nanoseconds())
		return
	}
	checksum = matmul(n)
	fmt.Printf("checksum %s\n", strconv.FormatFloat(checksum, 'g', 17, 64))
}
