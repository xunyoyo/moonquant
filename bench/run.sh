#!/usr/bin/env bash
# Reproduces the speed tables in bench/README.md.
#
#   bench/run.sh [output-dir]            (run from anywhere; default ./bench-results)
#   bench/extras.sh [output-dir]         error inputs, back-end consistency, sizes, cold start
#
# Needs: moon (0.1.20261126), python3 >= 3.10 with venv, a C compiler (native
# back end), network access for `pip install` on the first run.
# Environment overrides: MOON, PYTHON, BENCH_VENV, SCENARIOS, ROUNDS, SAMPLES.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
OUT="${1:-$PWD/bench-results}"
MOON="${MOON:-moon}"
PYTHON="${PYTHON:-python3}"
VENV="${BENCH_VENV:-$ROOT/_build/bench-venv}"
SCENARIOS="${SCENARIOS:-bs_formula,curve_lookup,bond_price,date_bizday,date_advance}"
ROUNDS="${ROUNDS:-5}"
SAMPLES="${SAMPLES:-15}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"

# --- python side: QuantLib-Python 1.44, NumPy, SciPy in one venv ---------------
if [ ! -x "$VENV/bin/python" ]; then
  "$PYTHON" -m venv "$VENV"
  "$VENV/bin/pip" install -q 'QuantLib==1.44' numpy scipy
fi
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 MKL_NUM_THREADS=1   # single thread everywhere

# --- environment record ---------------------------------------------------------
{
  date -u
  uname -srm
  lscpu | grep -E 'Model name|^CPU\(s\)|Thread|Core' || true
  "$MOON" version | head -1
  "$VENV/bin/python" -c 'import sys, QuantLib, numpy, scipy; print("python", sys.version.split()[0], "| QuantLib-Python", QuantLib.__version__, "| numpy", numpy.__version__, "| scipy", scipy.__version__)'
  # On a shared host: how often the cgroup CPU quota throttled us (see README).
  [ -r /sys/fs/cgroup/cpu.stat ] && grep -E 'nr_periods|nr_throttled' /sys/fs/cgroup/cpu.stat || true
} > "$OUT/env.txt" 2>&1

# Comparators: QuantLib-Python (C++ library through its Python bindings) and
# hand-written scalar pure Python.  Both are called one operation at a time, the
# same way the MoonBit loop calls the library.  Vectorised NumPy batch routines are
# a different execution model and are not part of these tables.

# --- moonquant (native) ----------------------------------------------------------
cd "$ROOT"
"$MOON" build --release --target native -j 8 bench >/dev/null
NATIVE="$ROOT/_build/native/release/build/bench/bench.exe"

# --- interleaved rounds: moonquant and every reference, same scenarios, same inputs
cd "$HERE/python"
"$PYTHON" "$HERE/driver.py" --rounds "$ROUNDS" --samples "$SAMPLES" --scenarios "$SCENARIOS" \
  --impl "moonquant-native=$NATIVE" \
  --impl "quantlib-python=$VENV/bin/python ql_bench.py" \
  --impl "pure-python=$VENV/bin/python pure_bench.py" \
  > "$OUT/results.txt"

# --- numbers first (checksum column), then times -----------------------------------
"$PYTHON" "$HERE/compare.py" "$OUT/results.txt" | tee "$OUT/summary.md"
