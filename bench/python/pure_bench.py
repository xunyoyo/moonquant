"""Pure Python (standard library only) reference runs.

Usage: python pure_bench.py [scenario ...]
"""
import datetime
import math
import random
import sys

from common import (
    formula_inputs,
    run_scenario,
    selected,
)

IMPL = "pure-python"
NAMES = [
    "bs_formula", "tree_american", "mc_european",
    "date_bizday", "date_advance",
]


def ncdf(x):
    return 0.5 * math.erfc(-x / math.sqrt(2.0))


def bs_formula():
    n = 1_000_000
    fwd, sd, disc, is_call = formula_inputs(n)
    log, ncdf_ = math.log, ncdf

    def run():
        s = 0.0
        for i in range(n):
            f, v, d = fwd[i], sd[i], disc[i]
            d1 = (log(f / 100.0) + 0.5 * v * v) / v
            d2 = d1 - v
            if is_call[i]:
                s += d * (f * ncdf_(d1) - 100.0 * ncdf_(d2))
            else:
                s += d * (100.0 * ncdf_(-d2) - f * ncdf_(-d1))
        return s

    run_scenario(IMPL, "bs_formula", n, 15, run)


def tree_american():
    steps, T, r, q, vol, K = 1000, 1.0, 0.05, 0.02, 0.25, 100.0
    dt = T / steps
    dx = vol * math.sqrt(dt)
    drift = (r - q - 0.5 * vol * vol) * dt
    pu = 0.5 + 0.5 * drift / dx
    pd = 1.0 - pu
    disc = math.exp(-r * dt)
    exp = math.exp

    def price(s0):
        v = [max(K - s0 * exp((2 * j - steps) * dx), 0.0) for j in range(steps + 1)]
        for i in range(steps - 1, -1, -1):
            for j in range(i + 1):
                cont = disc * (pd * v[j] + pu * v[j + 1])
                ex = K - s0 * exp((2 * j - i) * dx)
                v[j] = cont if cont > ex else ex
        return v[0]

    units = 20

    def run():
        return sum(price(90.0 + j) for j in range(units))

    run_scenario(IMPL, "tree_american", units, 3, run)


def mc_european():
    n, K, r, q, vol, T = 100_000, 100.0, 0.05, 0.02, 0.25, 1.0
    rng = random.Random(42)
    units = 10
    drift = (r - q - 0.5 * vol * vol) * T
    sig = vol * math.sqrt(T)
    exp = math.exp
    gauss = rng.gauss

    def run():
        s = 0.0
        for j in range(units):
            s0 = 95.0 + j
            acc = 0.0
            for _ in range(n):
                st = s0 * exp(drift + sig * gauss(0.0, 1.0))
                if st > K:
                    acc += st - K
            s += math.exp(-r * T) * acc / n
        return s

    run_scenario(IMPL, "mc_european", units, 3, run)


# ---- TARGET calendar (same rules as QuantLib's TARGET, years 2000-2025) ----

def easter_sunday(y):
    a, b, c = y % 19, y // 100, y % 100
    d, e = b // 4, b % 4
    f = (b + 8) // 25
    g = (b - f + 1) // 3
    h = (19 * a + b - d - g + 15) % 30
    i, k = c // 4, c % 4
    l = (32 + 2 * e + 2 * i - h - k) % 7
    m = (a + 11 * h + 22 * l) // 451
    month = (h + l - 7 * m + 114) // 31
    day = (h + l - 7 * m + 114) % 31 + 1
    return datetime.date(y, month, day)


def target_holidays():
    hol = set()
    for y in range(2000, 2030):
        e = easter_sunday(y).toordinal()
        hol.update([
            datetime.date(y, 1, 1).toordinal(),
            e - 2,  # Good Friday
            e + 1,  # Easter Monday
            datetime.date(y, 5, 1).toordinal(),
            datetime.date(y, 12, 25).toordinal(),
            datetime.date(y, 12, 26).toordinal(),
        ])
    hol.add(datetime.date(2001, 12, 31).toordinal())
    return hol


ORD0 = datetime.date(2000, 1, 1).toordinal()


def date_bizday():
    hol = target_holidays()
    n = 1_000_000
    fromord = datetime.date.fromordinal

    def run():
        c = 0
        for i in range(n):
            o = ORD0 + i % 9000
            if fromord(o).weekday() < 5 and o not in hol:
                c += 1
        return float(c)

    run_scenario(IMPL, "date_bizday", n, 15, run)


def date_advance():
    hol = target_holidays()
    n = 200_000
    fromord = datetime.date.fromordinal

    def is_biz(o):
        return fromord(o).weekday() < 5 and o not in hol

    def run():
        s = 0.0
        for i in range(n):
            o = ORD0 + i % 9000
            left = 5  # step forward 5 business days, no initial adjustment
            while left > 0:
                o += 1
                if is_biz(o):
                    left -= 1
            s += o - ORD0 + 36526
        return s

    run_scenario(IMPL, "date_advance", n, 15, run)


if __name__ == "__main__":
    for name in selected(NAMES, sys.argv):
        globals()[name]()
