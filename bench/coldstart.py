#!/usr/bin/env python3
"""Process cold-start time: wall time from fork/exec to exit, N runs each.

Usage: python3 coldstart.py N 'label=command line' ['label=command line' ...]

Every command computes one Black-Scholes price (or does nothing for the
interpreter-only baseline) and exits.  Output: median and minimum in ms.
"""
import shlex
import statistics
import subprocess
import sys
import time


def run_once(cmd):
    t0 = time.perf_counter()
    subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True)
    return (time.perf_counter() - t0) * 1000.0


def main():
    n = int(sys.argv[1])
    for spec in sys.argv[2:]:
        label, _, line = spec.partition("=")
        cmd = shlex.split(line)
        run_once(cmd)  # one untimed run: warm the page cache
        ts = [run_once(cmd) for _ in range(n)]
        print("COLD\t%s\t%d\t%.1f\t%.1f" % (label, n, statistics.median(ts), min(ts)))


if __name__ == "__main__":
    main()
