#!/usr/bin/env python3
"""Aggregate RESULT lines, check the numbers first, then print the timings.

Usage: python3 compare.py results/*.txt

Input lines (tab separated):
  RESULT impl name units reps median_ms min_ms mean_ms checksum bits_hex [clock]

For every scenario the checksum of each implementation is compared with the
checksum of `moonquant-native`.  The relative difference is printed next to the
timings; a timing is only meaningful where that difference is tiny (the Monte
Carlo reference with a different random generator is statistical, see README).
Ratios are  other / moonquant-native  (larger than 1: moonquant is faster).
"""
import collections
import sys

REF = "moonquant-native"
TOL = 1e-9


def load(paths):
    rows = collections.OrderedDict()
    for p in paths:
        with open(p) as fh:
            for line in fh:
                if not line.startswith("RESULT\t"):
                    continue
                f = line.rstrip("\n").split("\t")
                impl, name, units, reps, med, mn, mean, chk, bits = f[1:10]
                clock = f[10] if len(f) > 10 else "?"
                rows.setdefault(name, []).append(
                    dict(impl=impl, units=int(units), reps=int(reps), med=float(med),
                         mn=float(mn), mean=float(mean), chk=float(chk), bits=bits,
                         clock=clock)
                )
    return rows


def main(paths):
    rows = load(paths)
    for name, lst in rows.items():
        ref = next((r for r in lst if r["impl"] == REF), None)
        print("\n### %s  (%d units per run)\n" % (name, lst[0]["units"]))
        print("| implementation | clock | runs | min ms | median ms | us/unit (min) "
              "| min ratio | median ratio | checksum rel. diff | bit-identical |")
        print("|---|---|---:|---:|---:|---:|---:|---:|---:|:---:|")
        for r in lst:
            per = r["mn"] * 1000.0 / r["units"]
            head = "| %s | %s | %d | %.2f | %.2f | %.3f |" % (
                r["impl"], r["clock"], r["reps"], r["mn"], r["med"], per)
            if ref:
                rel = abs(r["chk"] - ref["chk"]) / max(abs(ref["chk"]), 1e-300)
                same = "yes" if r["bits"] == ref["bits"] else "no"
                flag = "" if rel <= TOL else " (!)"
                print("%s %.2f | %.2f | %.1e%s | %s |"
                      % (head, r["mn"] / ref["mn"], r["med"] / ref["med"], rel, flag, same))
            else:
                print("%s - | - | - | - |" % head)


if __name__ == "__main__":
    main(sys.argv[1:])
