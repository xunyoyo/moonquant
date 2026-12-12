# examples/bonds: comparison with QuantLib

MoonBit port of the QuantLib example `Examples/Bonds/Bonds.cpp` (QuantLib
v1.44, Copyright (C) 2008 Florent Grenier, QuantLib license). It builds a
bond-implied discounting curve and a deposit/swap Euribor forecasting curve,
prices a zero coupon, a fixed rate and a floating rate bond, and finishes with
a yield-to-price and price-to-yield round trip on the floating rate bond.

Run it:

```
moon run examples/bonds --target native
moon run examples/bonds --target wasm-gc
moon test -p xunyoyo/moonquant/examples/bonds
```

## Source of the reference numbers

| item | value |
| --- | --- |
| C++ example | `reference/QuantLib/Examples/Bonds/Bonds.cpp` (v1.44, tag `v1.44`), 441 lines |
| Reference implementation | QuantLib-Python **1.44** (`pip install QuantLib==1.44`, exact match, Python 3.12.3) |
| Reference script | `examples/bonds/reference.py`: same inputs and same call order as `Bonds.cpp`, prints 17 significant digits |
| Comparison script | `examples/bonds/compare.py reference.txt moonbit.txt [rel_tol]` |

The C++ example itself was not compiled or run: it has no expected-output
comment, and the Python binding wraps the same C++ 1.44 library, so the
numbers come from `reference.py`. The printed (2-decimal) table of the
MoonBit program is identical to the table obtained by formatting the
QuantLib-Python numbers the way `Bonds.cpp` does (`std::fixed`,
`setprecision(2)`, `io::rate` as `x.xx %`).

Mapping from `Bonds.cpp` (line numbers in that file) to `examples/bonds/main.mbt`:

| Bonds.cpp | what | MoonBit |
| --- | --- | --- |
| 57-71 | settlement date 2008-09-18, 3 settlement days, evaluation date = TARGET.advance(-3 days) = 2008-09-15 | `compute`, top |
| 89-142 | five `FixedRateBondHelper` (issue/maturity/coupon/clean price table) | `@helpers.FixedRateBondHelper::new` |
| 175 | `PiecewiseYieldCurve<Discount, LogLinear>` on the bonds, Actual365Fixed, ref. date = today | `@piecewise.PiecewiseYieldCurve::new(traits=Discount, interpolator=LogLinear)` |
| 184-254 | 6M deposit 3.385 %, swaps 2y/3y/5y/10y/15y (2.95/3.23/3.59/4.12/4.33 %), curve starting at spot = 2008-09-17 | `@helpers.DepositRateHelper`, `@helpers.SwapRateHelper::with_index` |
| 272-282 | zero coupon bond 116.92 redemption, 2003-08-15 to 2013-08-15 | `@qlbonds.ZeroCouponBond` |
| 284-299 | fixed 4.5 % annual bond 2007-05-15 to 2017-05-15, ActualActual(Bond) | `@qlbonds.FixedRateBond` |
| 301-331 | floating rate bond 6M Euribor + 0.1 %, with the two fixings, 2005-10-21 to 2010-10-21, end-of-month schedule | `@qlbonds.FloatingRateBond`, `Index::add_fixing` |
| 333-347 | `BlackIborCouponPricer` with `ConstantOptionletVolatility` of 0 | `@coupons_swaps.BlackIborCouponPricer`, `@optionlet.ConstantOptionletVolatility::with_settlement_days`, `setCouponPricer` |
| 349-350 | relink the two handles | `Handle::link_to` |
| 355-419 | result table (NPV, clean, dirty, accrued, previous/next coupon, yield) | `report` |
| 421-427 | "Yield to Clean Price", "Clean Price to Yield" | `report` |

## What was skipped

Nothing from `Bonds.cpp` was skipped: every instrument, curve, engine and
output line is ported and runs on the existing public API, and no code under
`ql/` was touched. Differences in form only:

- Each bond helper quote is a plain `SimpleQuote` wrapped with
  `@quotes.quote_handle`; the C++ uses a `RelinkableHandle<Quote>` per quote,
  which the example never relinks.
- Besides the table of the C++ example the program prints a
  "full precision" block (one `key value` per line, shortest round-trip
  doubles). `compare.py` reads that block. It also makes the raw numbers
  visible in the native and wasm-gc logs.
- The C++ `try/catch` becomes a `try ... catch` in `main` that prints the
  error and aborts.
- `Settings::set(evaluation_date=...)` is a global, as in C++. The test wraps
  `compute()` in `@observe.with_saved_settings`.

## Our output (native and wasm-gc)

`moon run examples/bonds --target native` and `--target wasm-gc` print exactly
the same bytes (checked with `diff`, 56 lines each):

```
Today: Monday, September 15th, 2008
Settlement date: Thursday, September 18th, 2008

                          ZC     Fixed  Floating
------------------------------------------------
 Net present value    100.92    107.32    102.85
       Clean price    100.93    105.79    101.66
       Dirty price    100.93    107.34    102.87
    Accrued coupon      0.00      1.55      1.21
   Previous coupon       N/A    4.50 %    2.70 %
       Next coupon       N/A    4.50 %    2.90 %
             Yield    3.00 %    3.65 %    2.20 %

Sample indirect computations (for the floating rate bond): 
------------------------------------------------
Yield to Clean Price: 101.66
Clean Price to Yield: 2.20 %

---- full precision (for REFERENCE.md) ----
today 39706
settlement 39709
bondcurve.node 39706 1
bondcurve.node 40421 0.958626203992416
bondcurve.node 40786 0.9307974107416715
bondcurve.node 41517 0.8616590443251612
bondcurve.node 43327 0.6817505307666499
bondcurve.node 50540 0.26020000023094225
deposwapcurve.node 39708 1
deposwapcurve.node 39889 0.9832657725048589
deposwapcurve.node 40438 0.9435567340645179
deposwapcurve.node 40805 0.9088437538779962
deposwapcurve.node 41534 0.8373058153258633
deposwapcurve.node 43360 0.6630239456804445
deposwapcurve.node 45187 0.5213051919991912
zc.npv 100.91551276513484
zc.clean 100.93340563716804
zc.dirty 100.93340563716804
zc.accrued 0
zc.yield 0.02997762024082744
fixed.npv 107.32255632807389
fixed.clean 105.78816054641844
fixed.dirty 107.34158520395269
fixed.accrued 1.5534246575342525
fixed.prevcoupon 0.045
fixed.nextcoupon 0.045
fixed.yield 0.03649458162114576
floating.npv 102.85300063638697
floating.clean 101.66290370227703
floating.dirty 102.87123703561036
floating.accrued 1.2083333333333335
floating.prevcoupon 0.027
floating.nextcoupon 0.029
floating.yield 0.022021731375841996
floating.yield_to_clean 101.6629037022771
floating.clean_to_yield 0.022021731375841996
```

(The zero coupon NPV, 100.92, differs from its clean price, 100.93, because
QuantLib's `NPV()` discounts to the evaluation date 2008-09-15 while the price
is quoted at the settlement date 2008-09-18. The zero coupon bond has no
accrual, so its clean and dirty prices coincide.)

## Tolerance and item-by-item comparison

Tolerance: relative error 1e-8 (`|moonquant - QuantLib| / |QuantLib|`; for the
one reference value that is exactly 0, the absolute error). No deviation from
the default was needed.

Result: 36 items compared, 0 above tolerance. The worst relative error is
2.9e-15 (zero coupon bond yield), which is floating-point round-off of the
solver and of the bootstrapped nodes (the last two deposit/swap nodes differ
in the 16th digit). Native and wasm-gc agree with each other bit for bit, so
the table is the same for both backends.

| item | QuantLib-Python 1.44 | moonquant | rel. error |
| --- | --- | --- | --- |
| today (serial) | 39706 | 39706 | 0 |
| settlement (serial) | 39709 | 39709 | 0 |
| bondcurve.node 39706 | 1 | 1 | 0 |
| bondcurve.node 40421 | 0.95862620399241605 | 0.95862620399241605 | 0 |
| bondcurve.node 40786 | 0.93079741074167155 | 0.93079741074167155 | 0 |
| bondcurve.node 41517 | 0.86165904432516116 | 0.86165904432516116 | 0 |
| bondcurve.node 43327 | 0.68175053076664993 | 0.68175053076664993 | 0 |
| bondcurve.node 50540 | 0.26020000023094225 | 0.26020000023094225 | 0 |
| deposwapcurve.node 39708 | 1 | 1 | 0 |
| deposwapcurve.node 39889 | 0.98326577250485891 | 0.98326577250485891 | 0 |
| deposwapcurve.node 40438 | 0.9435567340645179 | 0.9435567340645179 | 0 |
| deposwapcurve.node 40805 | 0.90884375387799621 | 0.90884375387799621 | 0 |
| deposwapcurve.node 41534 | 0.83730581532586335 | 0.83730581532586335 | 0 |
| deposwapcurve.node 43360 | 0.66302394568044432 | 0.66302394568044454 | 3.35e-16 |
| deposwapcurve.node 45187 | 0.52130519199919156 | 0.52130519199919123 | 6.39e-16 |
| zc.npv | 100.91551276513482 | 100.91551276513484 | 1.41e-16 |
| zc.clean | 100.93340563716802 | 100.93340563716804 | 1.41e-16 |
| zc.dirty | 100.93340563716802 | 100.93340563716804 | 1.41e-16 |
| zc.accrued | 0 | 0 | 0 |
| zc.yield | 0.029977620240827355 | 0.029977620240827441 | 2.89e-15 |
| fixed.npv | 107.32255632807389 | 107.32255632807389 | 0 |
| fixed.clean | 105.78816054641844 | 105.78816054641844 | 0 |
| fixed.dirty | 107.34158520395269 | 107.34158520395269 | 0 |
| fixed.accrued | 1.5534246575342525 | 1.5534246575342525 | 0 |
| fixed.prevcoupon | 0.044999999999999998 | 0.044999999999999998 | 0 |
| fixed.nextcoupon | 0.044999999999999998 | 0.044999999999999998 | 0 |
| fixed.yield | 0.036494581621145758 | 0.036494581621145758 | 0 |
| floating.npv | 102.85300063638697 | 102.85300063638697 | 0 |
| floating.clean | 101.66290370227703 | 101.66290370227703 | 0 |
| floating.dirty | 102.87123703561036 | 102.87123703561036 | 0 |
| floating.accrued | 1.2083333333333335 | 1.2083333333333335 | 0 |
| floating.prevcoupon | 0.027 | 0.027 | 0 |
| floating.nextcoupon | 0.029000000000000001 | 0.029000000000000001 | 0 |
| floating.yield | 0.022021731375841996 | 0.022021731375841996 | 0 |
| floating.yield_to_clean | 101.66290370227711 | 101.66290370227711 | 0 |
| floating.clean_to_yield | 0.022021731375841996 | 0.022021731375841996 | 0 |

The node keys are `<serial number of the date> <discount factor>`; 39706 is
2008-09-15, 39708 is 2008-09-17 (spot date).

## How to reproduce

```
python3 -m venv qlvenv && qlvenv/bin/pip install QuantLib==1.44
qlvenv/bin/python examples/bonds/reference.py > python.txt
moon run examples/bonds --target native > native.txt
moon run examples/bonds --target wasm-gc > wasm-gc.txt
python3 examples/bonds/compare.py python.txt native.txt
python3 examples/bonds/compare.py python.txt wasm-gc.txt
```

The same numbers are asserted by `examples/bonds/bonds_wbtest.mbt` (relative
tolerance 1e-8), run by `moon test -p xunyoyo/moonquant/examples/bonds`
(2 tests, passing on native and wasm-gc).
