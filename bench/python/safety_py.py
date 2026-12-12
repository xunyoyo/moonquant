"""Error-input behaviour of the reference implementations.

Usage: python safety_py.py <ql|np> [case]
Prints  CASE <impl> <id> <outcome>.  The raw out-of-range index cases can
crash the interpreter, so run.sh runs each of them in its own process.
"""
import math
import sys


def attempt(f):
    try:
        return f()
    except BaseException as e:  # noqa: BLE001 - we want to record everything
        return "%s: %s" % (type(e).__name__, str(e).strip().replace("\n", " ")[:160])


def ok(x):
    return "ok %r" % (x,)


def ql_cases():
    import QuantLib as ql

    today = ql.Date(15, 1, 2026)
    ql.Settings.instance().evaluationDate = today
    dc = ql.Actual365Fixed()

    def one_helper_curve():
        cal = ql.TARGET()
        h = ql.DepositRateHelper(
            ql.QuoteHandle(ql.SimpleQuote(0.03385)), ql.Period(6, ql.Months), 2,
            cal, ql.ModifiedFollowing, True, ql.Actual360(),
        )
        return ql.PiecewiseLogLinearDiscount(today, [h], dc)

    def expired():
        cal = ql.TARGET()
        rf = ql.YieldTermStructureHandle(ql.FlatForward(today, 0.05, dc))
        dv = ql.YieldTermStructureHandle(ql.FlatForward(today, 0.02, dc))
        vol = ql.BlackVolTermStructureHandle(ql.BlackConstantVol(today, cal, 0.25, dc))
        proc = ql.BlackScholesMertonProcess(ql.QuoteHandle(ql.SimpleQuote(100.0)), dv, rf, vol)
        opt = ql.VanillaOption(
            ql.PlainVanillaPayoff(ql.Option.Call, 100.0),
            ql.EuropeanExercise(ql.Date(31, 12, 2025)),
        )
        opt.setPricingEngine(ql.AnalyticEuropeanEngine(proc))
        return ok(opt.NPV())

    def empty_curve():
        c = ql.PiecewiseLogLinearDiscount(today, [], dc)
        return ok(c.discount(today + 365))

    def svd_temporary():
        # singularValues() returns a reference into the SVD object, which is a
        # temporary here: the C++ object is freed before the values are read.
        m = ql.Matrix(2, 2)
        m[0][0], m[0][1], m[1][0], m[1][1] = 2.0, 1.0, 1.0, 3.0
        sv = ql.SVD(m).singularValues()
        return ok(sv[0] + sv[1])

    return {
        "svd_temporary": svd_temporary,
        "bs_ok": lambda: ok(ql.blackFormula(ql.Option.Call, 100.0, 100.0, 0.2, 0.99)),
        "neg_vol": lambda: ok(ql.blackFormula(ql.Option.Call, 100.0, 100.0, -0.2)),
        "neg_strike": lambda: ok(ql.blackFormula(ql.Option.Call, -100.0, 100.0, 0.2)),
        "nan_forward": lambda: ok(ql.blackFormula(ql.Option.Call, 100.0, float("nan"), 0.2)),
        "iv_below_intrinsic": lambda: ok(
            ql.blackFormulaImpliedStdDev(ql.Option.Call, 100.0, 120.0, 5.0)),
        "invalid_date": lambda: ok(str(ql.Date(30, 2, 2026))),
        "serial_out_of_range": lambda: ok(str(ql.Date(-5))),
        "add_days_overflow": lambda: ok(str(today + 2000000000)),
        "curve_empty": empty_curve,
        "curve_past_max_date": lambda: ok(one_helper_curve().discount(today + 3650)),
        "curve_before_reference": lambda: ok(one_helper_curve().discount(today - 30)),
        "expired_option": expired,
        # raw SWIG indexing: no bounds check
        "matrix_get_checked": lambda: ok(ql.Matrix(2, 2)[5][5]),
        "array_get_checked": lambda: ok(ql.Array(3)[10]),
        "array_raw_oob": lambda: ok(ql.Array(3)[1000000]),
        "matrix_raw_oob": lambda: ok(ql.Matrix(2, 2)[1000][1000]),
    }


def np_cases():
    import datetime

    import numpy as np
    from scipy.optimize import brentq
    from scipy.special import ndtr

    def black(call, k, f, sd):
        d1 = (np.log(f / k) + 0.5 * sd * sd) / sd
        d2 = d1 - sd
        return f * ndtr(d1) - k * ndtr(d2) if call else k * ndtr(-d2) - f * ndtr(-d1)

    def iv():
        return ok(brentq(lambda s: black(True, 100.0, 120.0, s) - 5.0, 1e-6, 5.0))

    return {
        "svd_temporary": lambda: ok(float(np.linalg.svd(np.array([[2.0, 1.0], [1.0, 3.0]]))[1].sum())),
        "bs_ok": lambda: ok(float(0.99 * black(True, 100.0, 100.0, 0.2))),
        "neg_vol": lambda: ok(float(black(True, 100.0, 100.0, -0.2))),
        "neg_strike": lambda: ok(float(black(True, -100.0, 100.0, 0.2))),
        "nan_forward": lambda: ok(float(black(True, 100.0, float("nan"), 0.2))),
        "iv_below_intrinsic": iv,
        "invalid_date": lambda: ok(str(datetime.date(2026, 2, 30))),
        "array_get_checked": lambda: ok(float(np.zeros(3)[10])),
        "matrix_get_checked": lambda: ok(float(np.zeros((2, 2))[5, 5])),
        "array_raw_oob": lambda: ok(float(np.zeros(3)[1000000])),
        "matrix_raw_oob": lambda: ok(float(np.zeros((2, 2))[1000, 1000])),
    }


if __name__ == "__main__":
    import warnings

    warnings.simplefilter("ignore")
    which = sys.argv[1]
    table = ql_cases() if which == "ql" else np_cases()
    impl = "quantlib-python" if which == "ql" else "numpy-scipy"
    ids = sys.argv[2:] or [k for k in table if not k.endswith("raw_oob")]
    for cid in ids:
        if cid in table:
            print("CASE\t%s\t%s\t%s" % (impl, cid, attempt(table[cid])), flush=True)
