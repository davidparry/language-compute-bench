use std::env;
use std::hint::black_box;
use std::process::ExitCode;
use std::time::Instant;

fn main() -> ExitCode {
    match run() {
        Ok(()) => ExitCode::SUCCESS,
        Err(message) => {
            eprintln!("{message}");
            ExitCode::from(2)
        }
    }
}

fn run() -> Result<(), &'static str> {
    let args: Vec<String> = env::args().skip(1).collect();
    if args.len() != 3 {
        return Err("bad argument");
    }
    let kernel = args[0].as_str();
    let size: i64 = args[1].parse().map_err(|_| "bad argument")?;
    if size < 0 {
        return Err("bad argument");
    }
    let size = size as u64;
    let mode = args[2].as_str();
    match (kernel, mode) {
        ("sieve", "check") => {
            let (count, sum) = sieve(size);
            println!("count {count}");
            println!("sum {sum}");
        }
        ("sieve", "bench") => {
            for _ in 0..3 {
                black_box(sieve(black_box(size)));
            }
            let start = Instant::now();
            let (count, sum) = black_box(sieve(black_box(size)));
            let elapsed_ns = start.elapsed().as_nanos();
            println!("count {count}");
            println!("sum {sum}");
            println!("elapsed_ns {elapsed_ns}");
        }
        ("matmul", "check") => {
            let checksum = matmul(size);
            println!("checksum {checksum}");
        }
        ("matmul", "bench") => {
            for _ in 0..3 {
                black_box(matmul(black_box(size)));
            }
            let start = Instant::now();
            let checksum = black_box(matmul(black_box(size)));
            let elapsed_ns = start.elapsed().as_nanos();
            println!("checksum {checksum}");
            println!("elapsed_ns {elapsed_ns}");
        }
        _ => return Err("bad argument"),
    }
    Ok(())
}

fn sieve(limit: u64) -> (u64, u64) {
    let mut count: u64 = 0;
    let mut sum: u64 = 0;
    if limit < 2 {
        return (count, sum);
    }
    let mut mark = vec![0u8; limit as usize];
    let mut i: u64 = 2;
    while i < limit {
        if mark[i as usize] == 0 {
            count = count + 1;
            sum = sum + i;
            let p: u64 = i * i;
            if p < limit {
                let mut j: u64 = p;
                while j < limit {
                    mark[j as usize] = 1;
                    j = j + i;
                }
            }
        }
        i = i + 1;
    }
    (count, sum)
}

fn matmul(n: u64) -> f64 {
    const MODULUS: u64 = 2147483648;
    let mut state: u64 = 1;
    let n = n as usize;
    let cells = n * n;
    let mut a = Vec::with_capacity(cells);
    let mut b = Vec::with_capacity(cells);
    for _ in 0..cells {
        state = (1103515245 * state + 12345) % MODULUS;
        a.push((state % 1000) as f64 / 10.0);
    }
    for _ in 0..cells {
        state = (1103515245 * state + 12345) % MODULUS;
        b.push((state % 1000) as f64 / 10.0);
    }
    let mut checksum = 0.0;
    for i in 0..n {
        for j in 0..n {
            let mut acc = 0.0;
            for k in 0..n {
                acc = acc + a[i * n + k] * b[k * n + j];
            }
            checksum = checksum + acc;
        }
    }
    checksum
}
