"""Generate the European option fixture with QuantLib-Python 1.44."""

import json
from datetime import date
from pathlib import Path

import QuantLib as ql


def quantlib_date(value):
    return ql.Date(value.day, value.month, value.year)


def make_fixture():
    if ql.__version__ != "1.44":
        raise RuntimeError(f"Expected QuantLib 1.44, got {ql.__version__}")

    today = date(2026, 1, 2)
    expiry = date(2027, 3, 19)
    spot = 103.25
    strike = 100.0
    initial_rate = 0.035
    updated_rate = 0.0575
    dividend_rate = 0.0125
    volatility = 0.23
    calendar = ql.NullCalendar()
    day_count = ql.Actual365Fixed()
    reference = quantlib_date(today)

    settings = ql.Settings.instance()
    previous_date = settings.evaluationDate
    try:
        settings.evaluationDate = reference
        rate = ql.SimpleQuote(initial_rate)
        risk_free = ql.FlatForward(reference, ql.QuoteHandle(rate), day_count, ql.Continuous)
        dividends = ql.FlatForward(reference, dividend_rate, day_count, ql.Continuous)
        vol = ql.BlackConstantVol(reference, calendar, volatility, day_count)
        process = ql.BlackScholesMertonProcess(
            ql.QuoteHandle(ql.SimpleQuote(spot)),
            ql.YieldTermStructureHandle(dividends),
            ql.YieldTermStructureHandle(risk_free),
            ql.BlackVolTermStructureHandle(vol),
        )
        option = ql.VanillaOption(
            ql.PlainVanillaPayoff(ql.Option.Call, strike),
            ql.EuropeanExercise(quantlib_date(expiry)),
        )
        option.setPricingEngine(ql.AnalyticEuropeanEngine(process))
        initial_price = option.NPV()
        rate.setValue(updated_rate)
        updated_price = option.NPV()
    finally:
        settings.evaluationDate = previous_date

    return {
        "quantlib_version": ql.__version__,
        "evaluation_date": reference.serialNumber(),
        "expiry": quantlib_date(expiry).serialNumber(),
        "spot": spot,
        "strike": strike,
        "initial_rate": initial_rate,
        "updated_rate": updated_rate,
        "dividend_rate": dividend_rate,
        "volatility": volatility,
        "initial_price": initial_price,
        "updated_price": updated_price,
        "atol": 0.0,
        "rtol": 1e-12,
    }


if __name__ == "__main__":
    destination = Path(__file__).resolve().parents[1] / "testdata" / "vertical_slice.json"
    destination.write_text(json.dumps(make_fixture(), indent=2) + "\n", encoding="utf-8")
