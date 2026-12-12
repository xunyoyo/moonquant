# examples/fra: reference values and comparison

moonquant port of the QuantLib example `Examples/FRA/FRA.cpp` (v1.44,
Copyright (C) 2006 Allen Kuo; see `THIRD_PARTY_NOTICES.md`).

Run it with:

```
moon run examples/fra --target native
moon run examples/fra --target wasm-gc
moon test -p examples/fra --target native     # 4 tests
moon test -p examples/fra --target wasm-gc
```

Files: `main.mbt` (the example, section comments follow FRA.cpp),
`format.mbt` (C++ stream formatting helpers), `fra_wbtest.mbt` (tests that pin
the reference values below).

## What the example does and which API it uses

| FRA.cpp | line | moonquant |
| --- | --- | --- |
| `Euribor3M(euriborTermStructure)` with a relinkable handle | 49-50 | `@ibor.Euribor3M::new(forwarding=handle)` |
| `Settings::evaluationDate() = 23 May 2006` | 53 | `@observe.Settings::set(evaluation_date=Some(..))` |
| `calendar.advance(todaysDate, fixingDays, Days)` | 57 | `Calendar::advance` |
| `SimpleQuote` x5 (1x4, 2x5, 3x6, 6x9, 9x12), 3.0 / 3.1 / 3.2 / 3.3 / 3.4 % | 69-89 | `@quotes.SimpleQuote` |
| `FraRateHelper(h, m, m+3, fixingDays, cal, conv, eom, dc)` | 110-127 | `@helpers.FraRateHelper::new_months` |
| `PiecewiseYieldCurve<Discount, LogLinear>(settlement, helpers, ActualActual::ISDA)` | 149 | `@piecewise.PiecewiseYieldCurve::new(traits=Discount, interpolator=LogLinear)` |
| `euriborTermStructure.linkTo(curve)` | 164 | `Handle::link_to` |
| `ForwardRateAgreement(index, valueDate, Long, strike, 100.0)`, `forwardRate()`, `amount()`, `NPV()` | 172-203, 230-262 | `@forwards.ForwardRateAgreement::new`, `forward_rate`, `amount`, `@valuation.Instrument::npv` |
| 100 bp shift via `SimpleQuote::setValue` | 215-227 | `SimpleQuote::set_value` (the curve re-bootstraps through the quote observers) |

Nothing from FRA.cpp had to be skipped: every class the example uses exists in
`ql/` and no `ql/` code was changed.

Differences in the port (none affect numbers):

- C++ stream output has no MoonBit counterpart, so `format.mbt` reimplements
  `io::rate` (`3.000000 %`), `operator<<(InterestRate)` (simple compounding case
  only, which is all FRA.cpp prints) and the default `double` format (`%g`, 6
  significant digits). `InterestRate` has no `Show` impl in moonquant.
- `Date` and `Weekday` use the library `Show` impls, which already print
  `May 23rd, 2006` / `Tuesday` like the C++ library.
- The result is first collected in a struct (`compute()`), then printed, so the
  tests can read the numbers. The struct also keeps the bootstrapped discount
  factors; FRA.cpp does not print them, they are an extra check of the curve.
- The first printed line of the C++ program is an empty line (`std::endl`);
  the port prints it too.

## Reference values and source

- Source: `reference/QuantLib/Examples/FRA/FRA.cpp` (QuantLib v1.44).
- The C++ example was not compiled. The numbers come from QuantLib-Python
  **1.44** (PyPI wheel `QuantLib==1.44`, CPython 3.12.3, Linux x86_64),
  using the same inputs as FRA.cpp: Euribor3M, evaluation date 2006-05-23,
  quotes 3.0 / 3.1 / 3.2 / 3.3 / 3.4 % for 1x4 / 2x5 / 3x6 / 6x9 / 9x12,
  `PiecewiseLogLinearDiscount` with `ActualActual(ISDA)`, FRAs of notional 100
  with strike equal to the unshifted quote, then all quotes +0.01.
- Python script (condensed; `FraRateHelper` takes the same 8 arguments as in
  C++):

```python
import QuantLib as ql
hdl = ql.RelinkableYieldTermStructureHandle()
euribor3m = ql.Euribor3M(hdl)
today = ql.Date(23, 5, 2006); ql.Settings.instance().evaluationDate = today
cal = euribor3m.fixingCalendar(); fd = euribor3m.fixingDays()
settle = cal.advance(today, fd, ql.Days)
base = {1: .030, 2: .031, 3: .032, 6: .033, 9: .034}; months = [1, 2, 3, 6, 9]
q = {m: ql.SimpleQuote(base[m]) for m in months}
helpers = [ql.FraRateHelper(ql.QuoteHandle(q[m]), m, m + 3, fd, cal,
           euribor3m.businessDayConvention(), euribor3m.endOfMonth(),
           euribor3m.dayCounter()) for m in months]
curve = ql.PiecewiseLogLinearDiscount(settle, helpers, ql.ActualActual(ql.ActualActual.ISDA))
hdl.linkTo(curve)
def block(shift):
    for m in months:
        vd = cal.advance(settle, m, ql.Months, euribor3m.businessDayConvention())
        fra = ql.ForwardRateAgreement(euribor3m, vd, ql.Position.Long, base[m], 100.0)
        print(m, vd, fra.forwardRate().rate(), base[m] + shift, fra.amount(), fra.NPV())
block(0.0)
for m in months: q[m].setValue(base[m] + 0.01)
block(0.01)
```

## Tolerance

Default 1e-8 relative error (`fra_wbtest.mbt` uses `rtol = 1e-8`). The "should
be zero" lines are floating-point noise (|x| < 7e-13) in both libraries, so a
relative comparison is meaningless there; the test asserts `|x| < 1e-10` and
this document compares the noise values directly.

## Our output (identical on native and wasm-gc)

Output of `moon run examples/fra` (`diff` of the two backends is empty):

```

Today: Tuesday, May 23rd, 2006
Settlement date: Thursday, May 25th, 2006

Test FRA construction, NPV calculation, and FRA purchase

3m Term FRA, Months to Start: 1
strike FRA rate: 3.000000 %
FRA 3m forward rate: 3.000000 % Actual/360 simple compounding
FRA market quote: 3.000000 %
FRA amount [should be zero]: -1.2776e-13
FRA NPV [should be zero]: -1.27421e-13

3m Term FRA, Months to Start: 2
strike FRA rate: 3.100000 %
FRA 3m forward rate: 3.100000 % Actual/360 simple compounding
FRA market quote: 3.100000 %
FRA amount [should be zero]: -6.66612e-13
FRA NPV [should be zero]: -6.63245e-13

3m Term FRA, Months to Start: 3
strike FRA rate: 3.200000 %
FRA 3m forward rate: 3.200000 % Actual/360 simple compounding
FRA market quote: 3.200000 %
FRA amount [should be zero]: -5.39043e-13
FRA NPV [should be zero]: -5.34941e-13

3m Term FRA, Months to Start: 6
strike FRA rate: 3.300000 %
FRA 3m forward rate: 3.300000 % Actual/360 simple compounding
FRA market quote: 3.300000 %
FRA amount [should be zero]: 1.79361e-14
FRA NPV [should be zero]: 1.76522e-14

3m Term FRA, Months to Start: 9
strike FRA rate: 3.400000 %
FRA 3m forward rate: 3.400000 % Actual/360 simple compounding
FRA market quote: 3.400000 %
FRA amount [should be zero]: 1.25212e-14
FRA NPV [should be zero]: 1.2221e-14



Now take a 100 basis-point upward shift in FRA quotes and examine NPV

3m Term FRA, 100 notional, Months to Start = 1
strike FRA rate: 3.000000 %
FRA 3m forward rate: 4.000000 % Actual/360 simple compounding
FRA market quote: 4.000000 %
FRA amount [should be positive]: 0.25297
FRA NPV [should be positive]: 0.252076

3m Term FRA, 100 notional, Months to Start = 2
strike FRA rate: 3.100000 %
FRA 3m forward rate: 4.100000 % Actual/360 simple compounding
FRA market quote: 4.100000 %
FRA amount [should be positive]: 0.252906
FRA NPV [should be positive]: 0.251206

3m Term FRA, 100 notional, Months to Start = 3
strike FRA rate: 3.200000 %
FRA 3m forward rate: 4.200000 % Actual/360 simple compounding
FRA market quote: 4.200000 %
FRA amount [should be positive]: 0.258279
FRA NPV [should be positive]: 0.255665

3m Term FRA, 100 notional, Months to Start = 6
strike FRA rate: 3.300000 %
FRA 3m forward rate: 4.300000 % Actual/360 simple compounding
FRA market quote: 4.300000 %
FRA amount [should be positive]: 0.252778
FRA NPV [should be positive]: 0.247506

3m Term FRA, 100 notional, Months to Start = 9
strike FRA rate: 3.400000 %
FRA 3m forward rate: 4.400000 % Actual/360 simple compounding
FRA market quote: 4.400000 %
FRA amount [should be positive]: 0.249997
FRA NPV [should be positive]: 0.242151
```

Platform: moon 0.1.20261126 on seeta (Linux x86_64), `moon run examples/fra
--target native` and `--target wasm-gc`, run 2026-12-12.

## Item-by-item comparison

Dates: today Tuesday, May 23rd, 2006 and settlement Thursday, May 25th, 2006 are
identical to QuantLib-Python. The FRA value dates (Jun 26, Jul 25, Aug 25,
Nov 27 2006, Feb 26 2007) are not printed by FRA.cpp; they are implied by the
matching forward rates and FRA amounts below.

Full-precision values (shortest round-trip decimals) of moonquant and
QuantLib-Python 1.44. For every row the two are the same double, so the
relative error is 0 (limit 1e-8). All 62 doubles (10 FRA rows x 5 values plus
12 curve nodes) were compared mechanically: 62 of 62 bit-identical, on native
and on wasm-gc.

Before the shift (strike = quote, notional 100):

| months | forward rate | amount | NPV | rel. err. |
| --- | --- | --- | --- | --- |
| 1 | 0.02999999999999496 | -1.2776011733095494e-13 | -1.2742117344106244e-13 | 0 |
| 2 | 0.03099999999997371 | -6.66612047935585e-13 | -6.632448930971306e-13 | 0 |
| 3 | 0.031999999999979184 | -5.390426880128948e-13 | -5.349414700756489e-13 | 0 |
| 6 | 0.03300000000000071 | 1.7936122146086177e-14 | 1.76521644598281e-14 | 0 |
| 9 | 0.0340000000000005 | 1.2521174367629362e-14 | 1.2221005129489838e-14 | 0 |

The forward rates reproduce the quotes to about 5e-14 absolute (curve
bootstrap accuracy), and amount / NPV are zero within 7e-13, as FRA.cpp says
("should be zero").

After the +100 bp shift (strike = original quote, market quote = quote + 1 %):

| months | forward rate | amount | NPV | rel. err. |
| --- | --- | --- | --- | --- |
| 1 | 0.04000000000003788 | 0.2529696436437187 | 0.2520763430674034 | 0 |
| 2 | 0.04100000000000273 | 0.2529056661865812 | 0.25120596697395564 | 0 |
| 3 | 0.04200000000001323 | 0.2582786551928408 | 0.2556651888182518 | 0 |
| 6 | 0.04300000000287528 | 0.2527778083789955 | 0.24750569147819074 | 0 |
| 9 | 0.044000000000000136 | 0.24999725277744533 | 0.24215123635854696 | 0 |

All amounts and NPVs are positive, as FRA.cpp says ("should be positive").
The 6x9 forward rate is off from 4.3 % by 2.9e-12, the same in both libraries
(bootstrap solver tolerance), not a port difference.

Bootstrapped discount factors (not printed by FRA.cpp, pinned by the tests):

| node date | before shift | after shift |
| --- | --- | --- |
| May 25th, 2006 | 1 | 1 |
| September 26th, 2006 | 0.9897588775766242 | 0.9863856902600159 |
| October 25th, 2006 | 0.987128601766435 | 0.9829798707673844 |
| November 27th, 2006 | 0.9841683902492803 | 0.9791432763239242 |
| February 27th, 2007 | 0.9759379799516876 | 0.9685005315927104 |
| May 28th, 2007 | 0.9677101388529821 | 0.9579609350447885 |

Printed (6 significant digits) lines: all 20 `amount` / `NPV` strings in our
output equal `printf("%g")` of the QuantLib-Python values.

Deviations from tolerance: none.
