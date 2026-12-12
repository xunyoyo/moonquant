"""QuantLib-Python (SWIG bindings of the C++ QuantLib) reference runs.

Usage: python ql_bench.py [scenario ...]
"""
import sys

import QuantLib as ql

from common import (
    BOND_PRICE_YIELDS,
    BOND_YIELD_PRICES,
    formula_inputs,
    run_scenario,
    selected,
)

IMPL = "quantlib-python"
NAMES = [
    "bs_formula", "implied_vol", "tree_american", "mc_european",
    "curve_bootstrap", "curve_lookup", "bond_price", "bond_yield",
    "date_bizday", "date_advance", "linalg_svd", "linalg_cholesky",
]


def kinds_of(is_call):
    return [ql.Option.Call if c else ql.Option.Put for c in is_call]


def bs_formula():
    n = 1_000_000
    fwd, sd, disc, is_call = formula_inputs(n)
    kinds = kinds_of(is_call)
    bf = ql.blackFormula

    def run():
        s = 0.0
        for i in range(n):
            s += bf(kinds[i], 100.0, fwd[i], sd[i], disc[i])
        return s

    run_scenario(IMPL, "bs_formula", n, 15, run)


def implied_vol():
    n = 100_000
    fwd, sd, disc, is_call = formula_inputs(n)
    kinds = kinds_of(is_call)
    prices = [ql.blackFormula(kinds[i], 100.0, fwd[i], sd[i], disc[i]) for i in range(n)]
    ivs = ql.blackFormulaImpliedStdDev
    null = ql.nullDouble()

    def run():
        s = 0.0
        for i in range(n):
            s += ivs(kinds[i], 100.0, fwd[i], prices[i], disc[i], 0.0, null, 1.0e-10, 100)
        return s

    run_scenario(IMPL, "implied_vol", n, 15, run)


def equity_process(spot):
    today = ql.Date(15, 1, 2026)
    ql.Settings.instance().evaluationDate = today
    dc = ql.Actual365Fixed()
    cal = ql.TARGET()
    rf = ql.YieldTermStructureHandle(ql.FlatForward(today, 0.05, dc))
    div = ql.YieldTermStructureHandle(ql.FlatForward(today, 0.02, dc))
    vol = ql.BlackVolTermStructureHandle(ql.BlackConstantVol(today, cal, 0.25, dc))
    return ql.BlackScholesMertonProcess(ql.QuoteHandle(spot), div, rf, vol), today


def tree_american():
    spot = ql.SimpleQuote(100.0)
    process, today = equity_process(spot)
    expiry = ql.Date(15, 1, 2027)
    option = ql.VanillaOption(
        ql.PlainVanillaPayoff(ql.Option.Put, 100.0), ql.AmericanExercise(today, expiry)
    )
    option.setPricingEngine(ql.BinomialVanillaEngine(process, "crr", 1000))
    units = 20

    def run():
        s = 0.0
        for j in range(units):
            spot.setValue(90.0 + j)
            s += option.NPV()
        return s

    run_scenario(IMPL, "tree_american", units, 5, run)


def mc_european():
    spot = ql.SimpleQuote(100.0)
    process, today = equity_process(spot)
    expiry = ql.Date(15, 1, 2027)
    option = ql.VanillaOption(
        ql.PlainVanillaPayoff(ql.Option.Call, 100.0), ql.EuropeanExercise(expiry)
    )
    option.setPricingEngine(
        ql.MCEuropeanEngine(
            process, "PseudoRandom", timeSteps=1, requiredSamples=100000, seed=42
        )
    )
    units = 10

    def run():
        s = 0.0
        for j in range(units):
            spot.setValue(95.0 + j)
            s += option.NPV()
        return s

    run_scenario(IMPL, "mc_european", units, 5, run)


def build_curve(today):
    cal = ql.TARGET()
    fixing_days = 2
    helpers = [
        ql.DepositRateHelper(
            ql.QuoteHandle(ql.SimpleQuote(0.03385)),
            ql.Period(6, ql.Months),
            fixing_days,
            cal,
            ql.ModifiedFollowing,
            True,
            ql.Actual360(),
        )
    ]
    euribor = ql.Euribor6M()
    for years, rate in [(2, 0.0295), (3, 0.0323), (5, 0.0359), (10, 0.0412), (15, 0.0433)]:
        helpers.append(
            ql.SwapRateHelper(
                ql.QuoteHandle(ql.SimpleQuote(rate)),
                ql.Period(years, ql.Years),
                cal,
                ql.Annual,
                ql.Unadjusted,
                ql.Thirty360(ql.Thirty360.European),
                euribor,
            )
        )
    spot_date = cal.advance(today, fixing_days, ql.Days)
    curve = ql.PiecewiseLogLinearDiscount(spot_date, helpers, ql.Actual365Fixed())
    return curve, spot_date


def curve_bootstrap():
    today = ql.Date(15, 1, 2026)
    ql.Settings.instance().evaluationDate = today
    units = 50

    def run():
        s = 0.0
        for _ in range(units):
            curve, spot = build_curve(today)
            for k in range(1, 15):
                s += curve.discount(spot + ql.Period(k, ql.Years))
        return s

    run_scenario(IMPL, "curve_bootstrap", units, 15, run)


def curve_lookup():
    today = ql.Date(15, 1, 2026)
    ql.Settings.instance().evaluationDate = today
    curve, spot = build_curve(today)
    n = 200_000
    base = spot.serialNumber()
    dates = [ql.Date(base + (i % 5000)) for i in range(n)]
    curve.discount(dates[0])
    disc = curve.discount

    def run():
        s = 0.0
        for i in range(n):
            s += disc(dates[i])
        return s

    run_scenario(IMPL, "curve_lookup", n, 15, run)


def make_bond():
    today = ql.Date(15, 1, 2026)
    ql.Settings.instance().evaluationDate = today
    schedule = ql.Schedule(
        today, ql.Date(15, 1, 2036), ql.Period(ql.Annual), ql.NullCalendar(),
        ql.Unadjusted, ql.Unadjusted, ql.DateGeneration.Backward, False,
    )
    dc = ql.ActualActual(ql.ActualActual.Bond)
    bond = ql.FixedRateBond(0, 100.0, schedule, [0.045], dc, ql.Unadjusted, 100.0, today)
    return bond, dc


def bond_price():
    bond, dc = make_bond()
    n = 20_000
    ys = BOND_PRICE_YIELDS(n)
    cp = ql.BondFunctions.cleanPrice
    comp, freq = ql.Compounded, ql.Annual

    def run():
        s = 0.0
        for j in range(n):
            s += cp(bond, ys[j], dc, comp, freq)
        return s

    run_scenario(IMPL, "bond_price", n, 15, run)


def bond_yield():
    bond, dc = make_bond()
    n = 2_000
    prices = BOND_YIELD_PRICES(n)
    by = ql.BondFunctions.bondYield
    bps = [ql.BondPrice(p, ql.BondPrice.Clean) for p in prices]
    comp, freq = ql.Compounded, ql.Annual
    nodate = ql.Date()

    def run():
        s = 0.0
        for j in range(n):
            s += by(bond, bps[j], dc, comp, freq, nodate, 1.0e-10, 100, 0.05)
        return s

    run_scenario(IMPL, "bond_yield", n, 15, run)


def date_bizday():
    cal = ql.TARGET()
    n = 1_000_000
    D = ql.Date
    isb = cal.isBusinessDay

    def run():
        c = 0
        for i in range(n):
            if isb(D(36526 + i % 9000)):
                c += 1
        return float(c)

    run_scenario(IMPL, "date_bizday", n, 15, run)


def date_advance():
    cal = ql.TARGET()
    n = 200_000
    D = ql.Date
    adv = cal.advance

    def run():
        s = 0.0
        for i in range(n):
            s += adv(D(36526 + i % 9000), 5, ql.Days).serialNumber()
        return s

    run_scenario(IMPL, "date_advance", n, 15, run)


def test_matrix(n):
    m = ql.Matrix(n, n)
    for i in range(n):
        for j in range(n):
            v = ((31 * i + 17 * j) % 101) / 101.0 - 0.5
            if i == j:
                v += 1.0
            m[i][j] = v
    return m


def linalg_svd():
    n = 80
    a = test_matrix(n)
    units = 20

    def run():
        s = 0.0
        for _ in range(units):
            svd = ql.SVD(a)  # keep alive: singularValues() returns a reference
            sv = svd.singularValues()
            for i in range(n):
                s += sv[i]
        return s

    run_scenario(IMPL, "linalg_svd", units, 7, run)


def linalg_cholesky():
    n = 200
    # SPD input B B^T + n I, built with the same loops as bench/s_date_linalg.mbt
    # (untimed), so the matrix is bit-identical to the MoonBit one.
    b = [[((31 * i + 17 * j) % 101) / 101.0 - 0.5 + (1.0 if i == j else 0.0)
          for j in range(n)] for i in range(n)]
    a = ql.Matrix(n, n)
    for i in range(n):
        for j in range(n):
            v = 0.0
            for k in range(n):
                v = v + b[i][k] * b[j][k]
            if i == j:
                v = v + float(n)
            a[i][j] = v
    units = 20

    def run():
        s = 0.0
        for _ in range(units):
            l = ql.CholeskyDecomposition(a)
            for i in range(n):
                s += l[i][i]
        return s

    run_scenario(IMPL, "linalg_cholesky", units, 15, run)


if __name__ == "__main__":
    print("# QuantLib-Python", ql.__version__, file=sys.stderr)
    for name in selected(NAMES, sys.argv):
        globals()[name]()
