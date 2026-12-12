#!/usr/bin/env python3
"""Interleaved benchmark driver.

Why: the machine this is run on may be shared, so the speed of every process
drifts with the load of its neighbours.  Running all of one implementation and
then all of the next lets that drift masquerade as a difference between them.
The driver instead runs ROUNDS rounds; in each round it visits every scenario
and, inside it, every implementation (in a rotating order), each as its own
short process taking a few timed runs.  Samples from all rounds are pooled, so
every implementation sees the same mix of quiet and busy periods.

Usage:
  driver.py --rounds 5 --samples 15 --scenarios a,b,c \
            --impl 'label=command words ...' [--impl ...]

The command is called as  <command> <scenario>  with BENCH_REPS=<k> in the
environment and must print RESULT lines (bench/main.mbt, bench/python/*.py).
Scenarios an implementation does not have simply print nothing.
Pooled result lines go to stdout in the same RESULT format (reps = pooled
sample count), followed by a column with the pooled samples.
"""
import argparse
import math
import os
import shlex
import statistics
import subprocess
import sys

HEAVY = {"tree_american", "mc_european", "linalg_svd"}


def run_one(cmd, scenario, reps, extra_env):
    env = dict(os.environ)
    env.update(extra_env)
    env["BENCH_REPS"] = str(reps)
    out = subprocess.run(cmd + [scenario], env=env, stdout=subprocess.PIPE,
                         stderr=subprocess.DEVNULL, text=True, check=False).stdout
    lines = []
    for line in out.splitlines():
        f = line.split("\t")
        if f[0] == "RESULT" and len(f) >= 11:
            lines.append(f)
    return lines


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--rounds", type=int, default=5)
    ap.add_argument("--samples", type=int, default=15, help="pooled samples per implementation and scenario")
    ap.add_argument("--heavy-samples", type=int, default=5)
    ap.add_argument("--scenarios", required=True)
    ap.add_argument("--impl", action="append", required=True)
    ap.add_argument("--env", action="append", default=[], help="KEY=VALUE for every child")
    a = ap.parse_args()

    extra = dict(kv.split("=", 1) for kv in a.env)
    impls = []
    for spec in a.impl:
        label, _, line = spec.partition("=")
        impls.append((label, shlex.split(line)))
    scenarios = a.scenarios.split(",")

    pooled = {}  # (scenario, label) -> dict
    for rnd in range(a.rounds):
        for sc in scenarios:
            target = a.heavy_samples if sc in HEAVY else a.samples
            k = max(1, math.ceil(target / a.rounds))
            order = impls[rnd % len(impls):] + impls[: rnd % len(impls)]
            for label, cmd in order:
                for f in run_one(cmd, sc, k, extra):
                    # f = RESULT [impl] name units reps med min mean chk bits clock samples
                    # moonquant lines from main.mbt have no impl column; python ones do
                    # (and a python script may report several variants: keep their names)
                    off = 1 if f[1] != sc else 0
                    key = f[1] if off else label
                    units = int(f[2 + off])
                    chk, bits, clock = f[7 + off], f[8 + off], f[9 + off]
                    samples = [float(x) for x in f[10 + off].split(",")]
                    d = pooled.setdefault((sc, key), dict(units=units, chk=chk, bits=bits,
                                                          clock=clock, samples=[], bits_seen=set()))
                    d["samples"].extend(samples)
                    d["bits_seen"].add(bits)
        print("# round %d/%d done" % (rnd + 1, a.rounds), file=sys.stderr, flush=True)

    for (sc, label), d in sorted(pooled.items(), key=lambda kv: scenarios.index(kv[0][0])):
        if True:
            s = d["samples"]
            print("RESULT\t%s\t%s\t%d\t%d\t%r\t%r\t%r\t%s\t%s\t%s\t%s" % (
                label, sc, d["units"], len(s), statistics.median(s), min(s),
                statistics.fmean(s), d["chk"], d["bits"], d["clock"],
                ",".join(repr(x) for x in s)))
            if len(d["bits_seen"]) > 1:
                print("# WARNING: %s %s produced different checksums across rounds" % (label, sc),
                      file=sys.stderr)


if __name__ == "__main__":
    main()
