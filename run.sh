#!/bin/bash
# Time the four programs in SPEC.md. The timer is the shell, not one of the languages.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
BUILD="$ROOT/build"
RAW="$ROOT/results/raw"
# The machine default stays Java 21. This run uses Temurin 27 unless COMPUTE_JAVA_HOME is set.
JAVA_HOME="${COMPUTE_JAVA_HOME:-/Users/davidparry/code/github/toolchains/jdk-27.0.1.1+4/Contents/Home}"
if [[ -z "${PYTHON:-}" ]]; then
  PYTHON="/Users/davidparry/code/github/toolchains/Python.framework/Versions/3.15/bin/python3.15"
fi
JAVA="$JAVA_HOME/bin/java"
JAVAC="$JAVA_HOME/bin/javac"
RUNS=10
LANGUAGES=(java go rust python)

unset JAVA_TOOL_OPTIONS _JAVA_OPTIONS RUSTFLAGS

die() { echo "run.sh: $*" >&2; exit 1; }

need_sources() {
  [[ -f "$ROOT/python/main.py" ]] || die "missing python/main.py"
  [[ -f "$ROOT/java/Main.java" ]] || die "missing java/Main.java"
  [[ -f "$ROOT/go/main.go" ]] || die "missing go/main.go"
  [[ -f "$ROOT/rust/src/main.rs" ]] || die "missing rust/src/main.rs"
}

doctor() {
  [[ -x "$PYTHON" ]] || die "Python 3.15.2 not found at $PYTHON"
  [[ -x "$JAVA" && -x "$JAVAC" ]] || die "JDK not found at $JAVA_HOME"
  command -v go >/dev/null || die "go is not on PATH"
  command -v rustc >/dev/null || die "rustc is not on PATH"
  command -v cargo >/dev/null || die "cargo is not on PATH"
  local pyver
  pyver="$("$PYTHON" -c 'import sys; print("%d.%d.%d" % sys.version_info[:3])')"
  [[ "$pyver" == "3.15.2" ]] || die "need Python 3.15.2, found $pyver"
  local gil
  gil="$("$PYTHON" -c 'import sys; print(int(sys._is_gil_enabled()))')"
  [[ "$gil" == "1" ]] || die "need regular Python with the GIL on"
  echo "Python $("$PYTHON" -c 'import sys; print(sys.version.split()[0])') $("$PYTHON" -c 'import sys; print(sys.version)')"
  local javaver
  javaver="$("$JAVA" -version 2>&1 | head -1)"
  echo "$javaver"
  [[ "$javaver" == *27.0.1.1* ]] || die "need JDK 27.0.1.1, found $javaver"
  go version
  rustc --version
}

audit() {
  need_sources
  local hits
  hits="$(grep -nE 'numpy|threading|multiprocessing|ctypes|rayon|std::arch|unsafe|cgo|Thread|Executor' \
    "$ROOT/python/main.py" "$ROOT/java/Main.java" "$ROOT/go/main.go" "$ROOT/rust/src/main.rs" || true)"
  [[ -z "$hits" ]] || die "forbidden construct:
$hits"
  if grep -nE 'go[[:space:]]+func' "$ROOT/go/main.go" >/dev/null; then
    die "go/main.go starts a goroutine"
  fi
  if grep -nE '^[[:space:]]*(import|from)[[:space:]]+' "$ROOT/python/main.py" | grep -vE '(import|from)[[:space:]]+(sys|time)([[:space:]]|,|$)' >/dev/null; then
    die "python/main.py imports something other than sys and time"
  fi
  if grep -nE '^import ' "$ROOT/java/Main.java" | grep -vE '^import java\.lang\.' >/dev/null; then
    die "java/Main.java imports something outside java.lang"
  fi
  if grep -nE '^[[:space:]]*require[[:space:]]' "$ROOT/go/go.mod" >/dev/null; then
    die "go/go.mod has a require block"
  fi
  [[ -f "$ROOT/rust/Cargo.toml" ]] || die "missing rust/Cargo.toml"
  [[ -f "$ROOT/go/go.mod" ]] || die "missing go/go.mod"
  if awk '
    BEGIN { in_deps=0 }
    /^\[dependencies\]/ { in_deps=1; next }
    /^\[/ { in_deps=0 }
    in_deps && /[^[:space:]]/ { found=1 }
    END { exit found ? 0 : 1 }
  ' "$ROOT/rust/Cargo.toml"; then
    die "rust/Cargo.toml has dependencies"
  fi
  echo "audit ok"
}

build() {
  need_sources
  doctor
  audit
  mkdir -p "$BUILD/java"
  "$JAVAC" -d "$BUILD/java" "$ROOT/java/Main.java"
  ( cd "$ROOT/go" && CGO_ENABLED=0 go build -o "$BUILD/compute-go" . )
  cargo build --release --manifest-path "$ROOT/rust/Cargo.toml" --target-dir "$BUILD/rust-target"
  cp "$BUILD/rust-target/release/compute" "$BUILD/compute-rust"
  echo "build ok"
}

invoke() {
  local lang="$1"; shift
  case "$lang" in
    python) "$PYTHON" "$ROOT/python/main.py" "$@" ;;
    java) "$JAVA" -cp "$BUILD/java" Main "$@" ;;
    go) "$BUILD/compute-go" "$@" ;;
    rust) "$BUILD/compute-rust" "$@" ;;
    *) die "unknown language $lang" ;;
  esac
}

field() {
  local file="$1" key="$2"
  awk -v k="$key" '$1 == k { print $2; found=1 } END { exit found ? 0 : 1 }' "$file"
}

# relative error of got vs exp. exits 0 when within 1e-6, or both zero
close_enough() {
  awk -v got="$1" -v expected="$2" 'BEGIN {
    if (expected == 0 && got == 0) exit 0
    if (expected == 0) exit 1
    rel = (got - expected) / expected
    if (rel < 0) rel = -rel
    exit (rel <= 1e-6) ? 0 : 1
  }'
}

expect_sieve() {
  case "$1" in
    10) echo "4 17" ;;
    100) echo "25 1060" ;;
    1000) echo "168 76127" ;;
    1000000) echo "78498 37550402023" ;;
    *) return 1 ;;
  esac
}

expect_matmul() {
  case "$1" in
    1) echo "3392.5" ;;
    2) echo "24671.739999999998" ;;
    3) echo "93184.32" ;;
    *) return 1 ;;
  esac
}

check_one() {
  local lang="$1" kernel="$2" size="$3" out
  out="$(mktemp)"
  invoke "$lang" "$kernel" "$size" check >"$out"
  if [[ "$kernel" == "sieve" ]]; then
    local got count sum exp
    count="$(field "$out" count)"
    sum="$(field "$out" sum)"
    got="$count $sum"
    if exp="$(expect_sieve "$size")"; then
      [[ "$got" == "$exp" ]] || die "$lang sieve $size: got $got, expected $exp"
    fi
    echo "$got"
  else
    local got exp
    got="$(field "$out" checksum)"
    if exp="$(expect_matmul "$size")"; then
      close_enough "$got" "$exp" || die "$lang matmul $size: got $got, expected $exp"
    fi
    echo "$got"
  fi
  rm -f "$out"
}

check_all() {
  build
  local lang size kernel ref got
  for size in 10 100 1000 1000000; do
    for lang in "${LANGUAGES[@]}"; do
      check_one "$lang" sieve "$size" >/dev/null
    done
    echo "sieve $size ok"
  done
  for size in 1 2 3; do
    for lang in "${LANGUAGES[@]}"; do
      check_one "$lang" matmul "$size" >/dev/null
    done
    echo "matmul $size ok"
  done
  if [[ -f "$ROOT/sizes.env" ]]; then
    # shellcheck disable=SC1091
    source "$ROOT/sizes.env"
    for kernel in sieve matmul; do
      if [[ "$kernel" == "sieve" ]]; then size="$SIEVE_LIMIT"; else size="$MATMUL_N"; fi
      ref=""
      for lang in "${LANGUAGES[@]}"; do
        got="$(check_one "$lang" "$kernel" "$size")"
        if [[ -z "$ref" ]]; then
          ref="$got"
        elif [[ "$kernel" == "sieve" ]]; then
          [[ "$got" == "$ref" ]] || die "$lang sieve $size disagrees: $got vs $ref"
        else
          close_enough "$got" "$ref" || die "$lang matmul $size disagrees: $got vs $ref"
        fi
      done
      echo "$kernel $size agreed: $ref"
    done
  fi
}

median_of() {
  # numbers on stdin, one per line. odd count preferred.
  sort -n | awk '
    { a[NR] = $1 }
    END {
      if (NR == 0) exit 1
      if (NR % 2 == 1) printf "%.10f\n", a[(NR + 1) / 2]
      else printf "%.10f\n", (a[NR / 2] + a[NR / 2 + 1]) / 2
    }'
}

measure_lang() {
  local lang="$1" kernel="$2" size="$3"
  local dir="$RAW/$kernel/$lang"
  mkdir -p "$dir"
  local i out timefile elapsed wall user rss
  : >"$dir/elapsed.ns"
  : >"$dir/wall.s"
  : >"$dir/user.s"
  : >"$dir/rss.bytes"
  for i in $(seq 1 "$RUNS"); do
    out="$dir/run-$(printf '%02d' "$i").out"
    timefile="$dir/run-$(printf '%02d' "$i").time"
    case "$lang" in
      python) /usr/bin/time -l -p -o "$timefile" "$PYTHON" "$ROOT/python/main.py" "$kernel" "$size" bench >"$out" ;;
      java) /usr/bin/time -l -p -o "$timefile" "$JAVA" -cp "$BUILD/java" Main "$kernel" "$size" bench >"$out" ;;
      go) /usr/bin/time -l -p -o "$timefile" "$BUILD/compute-go" "$kernel" "$size" bench >"$out" ;;
      rust) /usr/bin/time -l -p -o "$timefile" "$BUILD/compute-rust" "$kernel" "$size" bench >"$out" ;;
    esac
    elapsed="$(field "$out" elapsed_ns)"
    wall="$(awk '/^real / { print $2 }' "$timefile")"
    user="$(awk '/^user / { print $2 }' "$timefile")"
    rss="$(awk '/maximum resident set size/ { print $1 }' "$timefile")"
    # discard the first process; JIT and caches make it a different measurement
    if [[ "$i" -ge 2 ]]; then
      echo "$elapsed" >>"$dir/elapsed.ns"
      echo "$wall" >>"$dir/wall.s"
      echo "$user" >>"$dir/user.s"
      echo "$rss" >>"$dir/rss.bytes"
    fi
    echo "$lang $kernel $size run $i elapsed_ns=$elapsed wall=$wall" >&2
  done
}

load_sizes() {
  [[ -f "$ROOT/sizes.env" ]] || die "sizes.env missing; run ./run.sh pilot"
  # shellcheck disable=SC1091
  source "$ROOT/sizes.env"
  [[ -n "${SIEVE_LIMIT:-}" && -n "${MATMUL_N:-}" ]] || die "sizes.env is incomplete"
}

pilot_kernel() {
  local kernel="$1"; shift
  local size ns best best_dist dist target=22500000000
  best=""
  best_dist=""
  for size in "$@"; do
    local out
    out="$(mktemp)"
    invoke python "$kernel" "$size" bench >"$out"
    ns="$(field "$out" elapsed_ns)"
    rm -f "$out"
    echo "pilot $kernel $size ${ns}ns" >&2
    dist=$(( ns > target ? ns - target : target - ns ))
    if [[ -z "$best" || "$dist" -lt "$best_dist" ]]; then
      best="$size"
      best_dist="$dist"
    fi
    if (( ns >= 15000000000 && ns <= 30000000000 )); then
      echo "$size"
      return
    fi
    if (( ns > 45000000000 )); then
      echo "$best"
      return
    fi
  done
  echo "$best"
}

pilot() {
  build
  local sieve matmul
  sieve="$(pilot_kernel sieve 250000000 300000000 400000000)"
  matmul="$(pilot_kernel matmul 700 800 900)"
  cat >"$ROOT/sizes.env" <<EOF
SIEVE_LIMIT=$sieve
MATMUL_N=$matmul
EOF
  echo "wrote sizes.env: sieve $sieve, matmul $matmul"
}

measure() {
  load_sizes
  check_all
  mkdir -p "$RAW"
  measure_lang java sieve "$SIEVE_LIMIT"
  measure_lang go sieve "$SIEVE_LIMIT"
  measure_lang rust sieve "$SIEVE_LIMIT"
  measure_lang python sieve "$SIEVE_LIMIT"
  measure_lang java matmul "$MATMUL_N"
  measure_lang go matmul "$MATMUL_N"
  measure_lang rust matmul "$MATMUL_N"
  measure_lang python matmul "$MATMUL_N"
  write_summary
}

write_summary() {
  load_sizes
  local pyver javaver gover rustver machine cores mem
  pyver="$("$PYTHON" -c 'import sys; print(sys.version)')"
  javaver="$("$JAVA" -version 2>&1 | head -3 | tr '\n' ' ')"
  gover="$(go version)"
  rustver="$(rustc --version)"
  machine="$(sysctl -n machdep.cpu.brand_string)"
  cores="$(sysctl -n hw.ncpu)"
  mem="$(( $(sysctl -n hw.memsize) / 1024 / 1024 / 1024 ))"
  mkdir -p "$ROOT/results"
  {
    echo "# Results"
    echo
    echo "Measured on ${machine}, ${cores} cores, ${mem} GB, on $(date +%Y-%m-%d)."
    echo
    echo "Python is 3.15.2 from python.org, the ordinary installer, GIL on. Java is Temurin ${javaver}. ${gover}. rustc ${rustver}."
    echo
    echo "Steady-state seconds are the median of nine process runs. The first of ten runs is discarded. Each process warms the kernel three times, then times one pass with a monotonic clock. Wall seconds and peak memory are the median of \`/usr/bin/time -l\` around the whole process, so startup is included there and nowhere in the steady-state column. Ratios use Rust as 1."
    echo
    summary_kernel sieve "$SIEVE_LIMIT"
    echo
    summary_kernel matmul "$MATMUL_N"
  } >"$ROOT/results/summary.md"
  echo "wrote results/summary.md"
}

summary_kernel() {
  local kernel="$1" size="$2" lang med_ns med_wall med_rss rust_ns winner win_ns ratio
  rust_ns="$(median_of <"$RAW/$kernel/rust/elapsed.ns")"
  winner=""
  win_ns=""
  if [[ "$kernel" == "sieve" ]]; then
    echo "## Sieve, limit ${size}"
  else
    echo "## Matrix multiply, N = ${size}"
  fi
  echo
  echo "| Language | Steady-state seconds | vs Rust | Process wall seconds | Peak memory MB |"
  echo "| --- | --- | --- | --- | --- |"
  for lang in "${LANGUAGES[@]}"; do
    med_ns="$(median_of <"$RAW/$kernel/$lang/elapsed.ns")"
    med_wall="$(median_of <"$RAW/$kernel/$lang/wall.s")"
    med_rss="$(median_of <"$RAW/$kernel/$lang/rss.bytes")"
    ratio="$(awk -v a="$med_ns" -v b="$rust_ns" 'BEGIN { printf "%.2f", a / b }')"
    awk -v lang="$lang" -v ns="$med_ns" -v ratio="$ratio" -v wall="$med_wall" -v rss="$med_rss" 'BEGIN {
      name = lang
      if (lang == "java") name = "Java"
      if (lang == "go") name = "Go"
      if (lang == "rust") name = "Rust"
      if (lang == "python") name = "Python"
      printf "| %s | %.3f | %s | %.3f | %.1f |\n", name, ns / 1e9, ratio, wall, rss / 1048576
    }'
    if [[ -z "$win_ns" ]] || awk -v a="$med_ns" -v b="$win_ns" 'BEGIN { exit !(a < b) }'; then
      winner="$lang"
      win_ns="$med_ns"
    fi
  done
  echo
  echo "Winner: ${winner}."
}

cmd="${1:-}"
case "$cmd" in
  doctor) doctor ;;
  audit) audit ;;
  build) build ;;
  check) check_all ;;
  pilot) pilot ;;
  measure) measure ;;
  *) die "usage: ./run.sh doctor|build|check|pilot|measure" ;;
esac
