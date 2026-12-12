#!/usr/bin/env python3
"""Cross-back-end consistency table.

Usage: python3 consistency.py native.txt wasm-gc.txt js.txt

Each file holds the RESULT lines of one back end (bench/main.mbt format, run
with BENCH_REPS=1).  Every checksum is the sum of all values a scenario
produces (up to 1,000,000 prices), so equal 64-bit patterns mean every single
addend agreed to the last bit, barring an astronomically unlikely cancellation.
For checksums that differ, the distance in ulps is printed.
"""
import struct
import sys


def load(path):
    out = {}
    with open(path) as fh:
        for line in fh:
            f = line.rstrip("\n").split("\t")
            if f[0] == "RESULT":
                out[f[1]] = (f[8], float(f[7]))  # bits hex, value
    return out


def ulps(a, b):
    ia = struct.unpack(">q", struct.pack(">d", a))[0]
    ib = struct.unpack(">q", struct.pack(">d", b))[0]
    return abs(ia - ib)


def main(paths):
    names = [p.rsplit("/", 1)[-1].rsplit(".", 1)[0] for p in paths]
    data = [load(p) for p in paths]
    print("| scenario | " + " | ".join(names) + " | identical |")
    print("|---|" + "---|" * len(names) + ":---:|")
    all_same = True
    for sc in data[0]:
        cells, same = [], True
        for d in data:
            bits, _ = d.get(sc, ("missing", 0.0))
            cells.append("`%s`" % bits)
            same = same and bits == data[0][sc][0]
        note = "yes" if same else "no (%s ulp)" % ", ".join(
            str(ulps(data[0][sc][1], d[sc][1])) for d in data[1:] if sc in d)
        all_same = all_same and same
        print("| %s | %s | %s |" % (sc, " | ".join(cells), note))
    print("\nall checksums identical across %d back ends: %s" % (len(paths), "yes" if all_same else "NO"))


if __name__ == "__main__":
    main(sys.argv[1:])
