"""Shared helpers for the reference implementations (same inputs, same output
format as the MoonBit harness in bench/main.mbt).

Output line (tab separated):
  RESULT impl name units reps median_ms min_ms mean_ms checksum checksum_bits_hex clock samples_ms

clock = thread-cpu (CPU time of the benchmarking thread, the default) or wall
(set BENCH_CLOCK=wall).  CPU time is used because the benchmark host is shared
and CPU-throttled by other jobs; see bench/README.md.
"""
import os
import math
import statistics
import struct
import sys
import time

WARMUP = 2
CLOCK = os.environ.get("BENCH_CLOCK", "cpu")
_now = time.perf_counter if CLOCK == "wall" else time.thread_time


def bits_hex(x):
    return struct.pack(">d", x).hex()


def run_scenario(impl, name, units, reps, fn):
    """fn() -> float checksum; executes `units` operations."""
    checksum = 0.0
    for _ in range(WARMUP):
        checksum = fn()
    reps = int(os.environ.get("BENCH_REPS", reps))
    times = []
    for _ in range(reps):
        t0 = _now()
        checksum = fn()
        times.append((_now() - t0) * 1000.0)
    print(
        "RESULT\t%s\t%s\t%d\t%d\t%r\t%r\t%r\t%r\t%s\t%s\t%s"
        % (
            impl,
            name,
            units,
            reps,
            statistics.median(times),
            min(times),
            statistics.fmean(times),
            float(checksum),
            bits_hex(float(checksum)),
            "wall" if CLOCK == "wall" else "thread-cpu",
            ",".join(repr(t) for t in times),
        ),
        flush=True,
    )


def wanted(argv):
    return set(a for a in argv[1:])


def selected(names, argv):
    w = wanted(argv)
    return [n for n in names if not w or n in w]


# ---- inputs shared with bench/s_formula.mbt ------------------------------

def formula_inputs(n):
    fwd = [85.0 + (i % 301) * 0.1 for i in range(n)]
    sd = [
        (0.15 + (i % 91) * 0.005) * math.sqrt(0.25 + (i % 8) * 0.25)
        for i in range(n)
    ]
    disc = [1.0 / (1.0 + 0.03 * (0.25 + (i % 8) * 0.25)) for i in range(n)]
    is_call = [i % 2 == 0 for i in range(n)]
    return fwd, sd, disc, is_call


# ---- bond closed form (bench/s_curve_bond.mbt) -----------------------------

def bond_closed_form(y):
    pv = 0.0
    df = 1.0
    for _ in range(10):
        df = df / (1.0 + y)
        pv = pv + 4.5 * df
    return pv + 100.0 * df


BOND_PRICE_YIELDS = lambda n: [0.01 + j * 0.000001 for j in range(n)]
BOND_YIELD_PRICES = lambda n: [bond_closed_form(0.01 + j * 0.00002) for j in range(n)]
