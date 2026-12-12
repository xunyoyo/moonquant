#!/usr/bin/env bash
# Non-speed evidence for bench/README.md: error handling, cross-back-end
# consistency, deployment size and cold start.
#
#   bench/extras.sh [output-dir]       (same environment overrides as run.sh;
#                                       QL_PY / NP_PY may point at separate venvs)
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
OUT="${1:-$PWD/bench-results}"
MOON="${MOON:-moon}"
PYTHON="${PYTHON:-python3}"
NODE="${NODE:-node}"
VENV="${BENCH_VENV:-$ROOT/_build/bench-venv}"
QL_PY="${QL_PY:-$VENV/bin/python}"
NP_PY="${NP_PY:-$VENV/bin/python}"
MOONRUN="${MOONRUN:-$(dirname "$(command -v "$MOON")")/moonrun}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
cd "$ROOT"
B="$ROOT/_build"
SAFETY_NATIVE="$B/native/release/build/bench/safety/safety.exe"
SAFETY_WASM="$B/wasm-gc/release/build/bench/safety/safety.wasm"
SAFETY_JS="$B/js/release/build/bench/safety/safety.js"
BENCH_NATIVE="$B/native/release/build/bench/bench.exe"
BENCH_WASM="$B/wasm-gc/release/build/bench/bench.wasm"
BENCH_JS="$B/js/release/build/bench/bench.js"

for t in native wasm-gc js; do
  "$MOON" build --release --target "$t" -j 8 bench bench/safety >/dev/null
done

# --- 1. error inputs ----------------------------------------------------------
"$SAFETY_NATIVE" > "$OUT/safety-native.txt"
"$MOONRUN" "$SAFETY_WASM" > "$OUT/safety-wasm-gc.txt"
"$NODE" "$SAFETY_JS" > "$OUT/safety-js.txt"
(cd "$HERE/python" && "$QL_PY" safety_py.py ql > "$OUT/safety-ql.txt" && "$NP_PY" safety_py.py np > "$OUT/safety-np.txt")
echo "### error inputs" | tee "$OUT/extras.md"
"$PYTHON" "$HERE/python/safety_table.py" "$OUT/safety-native.txt" "$OUT/safety-wasm-gc.txt" \
  "$OUT/safety-js.txt" "$OUT/safety-ql.txt" "$OUT/safety-np.txt" | tee -a "$OUT/extras.md"

echo -e "\n### raw out-of-range index (no checked accessor): exit status and message" | tee -a "$OUT/extras.md"
for c in array_raw_oob matrix_raw_oob; do
  set +e
  msg="$("$SAFETY_NATIVE" "$c" 2>&1)"; rc=$?
  set -e
  echo "- moonquant native \`$c\`: exit $rc, message: ${msg}" | tee -a "$OUT/extras.md"
done
(cd "$HERE/python" && for c in matrix_raw_oob array_raw_oob; do
  "$QL_PY" safety_py.py ql "$c" | sed "s/^CASE\t[^\t]*\t/- quantlib-python \`/; s/\t/\`: /"
done) | tee -a "$OUT/extras.md"

# --- 2. cross back-end consistency (one run of every scenario, bit patterns) ---
BENCH_REPS=1 "$BENCH_NATIVE" > "$OUT/consistency-native.txt"
BENCH_REPS=1 "$MOONRUN" "$BENCH_WASM" > "$OUT/consistency-wasm-gc.txt"
BENCH_REPS=1 "$NODE" "$BENCH_JS" > "$OUT/consistency-js.txt"
echo -e "\n### cross back-end consistency (sum of all outputs of a scenario, IEEE-754 bit pattern)" | tee -a "$OUT/extras.md"
"$PYTHON" "$HERE/consistency.py" "$OUT/consistency-native.txt" "$OUT/consistency-wasm-gc.txt" \
  "$OUT/consistency-js.txt" | tee -a "$OUT/extras.md"

# --- 3. deployment: artefact sizes, dependencies, install size ------------------
echo -e "\n### artefacts (program that prices with the Black formula, bootstraps a curve and runs an option engine)" | tee -a "$OUT/extras.md"
for f in "$SAFETY_NATIVE" "$SAFETY_WASM" "$SAFETY_JS"; do
  printf -- '- %s: %s bytes, %s bytes gzip -9\n' "${f#$B/}" "$(stat -c %s "$f")" "$(gzip -9 -c "$f" | wc -c)" | tee -a "$OUT/extras.md"
done
echo "- shared libraries of the native binary:" | tee -a "$OUT/extras.md"
ldd "$SAFETY_NATIVE" | sed 's/^\s*/    /' | tee -a "$OUT/extras.md"
WHEEL_DIR="$(mktemp -d)"
"$NP_PY" -m pip download 'QuantLib==1.44' --no-deps -q -d "$WHEEL_DIR" 2>/dev/null || true
for w in "$WHEEL_DIR"/*.whl; do
  [ -e "$w" ] && printf -- '- pip wheel %s: %s bytes\n' "$(basename "$w")" "$(stat -c %s "$w")" | tee -a "$OUT/extras.md"
done
rm -r "$WHEEL_DIR"
QLDIR="$("$QL_PY" -c 'import QuantLib, os; print(os.path.dirname(QuantLib.__file__))')"
printf -- '- installed QuantLib-Python package directory: %s KiB\n' "$(du -sk "$QLDIR" | cut -f1)" | tee -a "$OUT/extras.md"

# --- 4. cold start: process start to first price -------------------------------
echo -e "\n### cold start (median of 30 process runs, ms): exec to exit after pricing one option" | tee -a "$OUT/extras.md"
"$PYTHON" "$HERE/coldstart.py" 30 \
  "moonquant-native=$SAFETY_NATIVE bs_ok" \
  "moonquant-js(node)=$NODE $SAFETY_JS bs_ok" \
  "moonquant-wasm-gc(moonrun)=$MOONRUN $SAFETY_WASM bs_ok" \
  "python-startup-only=$QL_PY -c pass" \
  "quantlib-python=$QL_PY -c 'import QuantLib as ql; ql.blackFormula(ql.Option.Call, 100.0, 100.0, 0.2, 0.99)'" \
  "numpy+scipy=$NP_PY -c 'import numpy, scipy.special as s; s.ndtr(numpy.float64(0.1))'" \
  | tee -a "$OUT/extras.md"
