#!/usr/bin/env python3
"""Merge CASE lines into a markdown table.

Usage: safety_table.py moon-native.txt moon-wasm-gc.txt moon-js.txt ql.txt np.txt
Moon files: CASE <id> <outcome>.  Python files: CASE <impl> <id> <outcome>.
"""
import sys


def load(path, python):
    out, order = {}, []
    with open(path) as fh:
        for line in fh:
            f = line.rstrip("\n").split("\t")
            if f[0] != "CASE":
                continue
            cid, outcome = (f[2], f[3]) if python else (f[1], f[2])
            out[cid] = outcome
            order.append(cid)
    return out, order


def short(s, n=70):
    s = s.replace("|", "/")
    return s if len(s) <= n else s[: n - 1] + "..."


def main(native, wasm, js, ql, npy):
    mn, order = load(native, False)
    mw, _ = load(wasm, False)
    mj, _ = load(js, False)
    qq, _ = load(ql, True)
    nn, _ = load(npy, True)
    print("| case | moonquant (native) | same on wasm-gc / js | QuantLib-Python | NumPy/SciPy |")
    print("|---|---|:---:|---|---|")
    for cid in order:
        same = "yes" if mn[cid] == mw.get(cid) == mj.get(cid) else "NO"
        print("| `%s` | %s | %s | %s | %s |" % (
            cid, short(mn[cid]), same, short(qq.get(cid, "-")), short(nn.get(cid, "-"))))


if __name__ == "__main__":
    main(*sys.argv[1:6])
