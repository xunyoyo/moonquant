#!/usr/bin/env python3
# Compare the "key value" dump printed by `moon run examples/bonds` with the
# one printed by reference.py (QuantLib-Python).
#
#   python3 compare.py reference.txt moonbit.txt [rel_tol]
#
# Relative error |a-b|/|b|; when the reference is exactly 0 the absolute error
# is used instead. Exit code 1 if any item exceeds the tolerance.
import sys


def load(path):
    out = {}
    order = []
    lines = open(path).read().splitlines()
    # moonquant output: only the block after the full-precision marker is data
    for i, line in enumerate(lines):
        if line.startswith("---- full precision"):
            lines = lines[i + 1:]
            break
    for line in lines:
        parts = line.split()
        if len(parts) < 2 or line.startswith("#") or line.startswith("-"):
            continue
        if parts[0] in ("today", "settlement"):
            key, val = parts[0], parts[1]
        elif ".node" in parts[0]:
            key, val = parts[0] + " " + parts[1], parts[2]
        else:
            key, val = parts[0], parts[1]
        try:
            out[key] = float(val)
            order.append(key)
        except ValueError:
            pass
    return out, order


ref, order = load(sys.argv[1])
got, _ = load(sys.argv[2])
tol = float(sys.argv[3]) if len(sys.argv) > 3 else 1e-8
worst = 0.0
bad = 0
print("| item | QuantLib-Python | moonquant | rel. error |")
print("| --- | --- | --- | --- |")
for k in order:
    if k not in got:
        print("| %s | %.17g | MISSING | - |" % (k, ref[k]))
        bad += 1
        continue
    a, b = got[k], ref[k]
    err = abs(a - b) / abs(b) if b != 0 else abs(a - b)
    worst = max(worst, err)
    if err > tol:
        bad += 1
    print("| %s | %.17g | %.17g | %.2e |" % (k, b, a, err))
extra = [k for k in got if k not in ref]
print()
print("items compared: %d, worst error: %.3e, tolerance: %g, failures: %d, extra keys: %s"
      % (len(order), worst, tol, bad, extra))
sys.exit(1 if bad or extra else 0)
