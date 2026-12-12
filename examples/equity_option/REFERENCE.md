# examples/equity_option: reference values

Port of QuantLib `Examples/EquityOption/EquityOption.cpp` (v1.44).

Run it:

```
moon run examples/equity_option --target native
moon run examples/equity_option --target wasm-gc
moon test examples/equity_option --target native   # asserts the table below
```

## Source and reference

- C++ example: `reference/QuantLib/Examples/EquityOption/EquityOption.cpp`.
  - Inputs: lines 53-66 (put, S = 36, K = 40, q = 0, r = 6%, sigma = 20%,
    today 15 May 1998, settlement 17 May 1998, maturity 17 May 1999, Actual/365F).
  - Bermudan exercise dates: lines 90-92 (settlement + 3, 6, 9, 12 months).
  - Engines: lines 119-392 (Black-Scholes 122, Vasicek 132, Heston 149, Bates 163,
    Barone-Adesi/Whaley 178, Bjerksund/Stensland 188, QD+ 198-226, Integral 229,
    finite differences 239-253, binomial trees 256-344, MC 347-392).
- Reference numbers: QuantLib-Python **1.44** (`pip install QuantLib==1.44`, wheel `QuantLib 1.44`,
  Python 3.12 venv on seeta), script `reference.py` in this directory. It repeats the
  C++ example one-to-one (same inputs, same engines, steps 801/800 for finite differences and trees,
  MC seed 42, 4096 calibration samples, 100 steps for Longstaff-Schwartz, 32768 Sobol samples).
- One deviation in `reference.py`: `AnalyticBlackVasicekEngine` is not exposed by the SWIG
  wrapper. The script replays `analyticeuropeanvasicekengine.cpp::calculate()`  with QuantLib's own `Vasicek.discountBond`, `SimpsonIntegral(1e-5, 1000)` and normal CDF.
- moonquant uses `GeneralizedBlackScholesProcess` where the C++ example uses
  `BlackScholesMertonProcess`: the engines take the generalized type, and the two are
  built from the same four arguments, so the numbers are identical.

## Output (identical text on native and wasm-gc)

```

Option type = Put
Maturity = May 17th, 1999
Underlying price = 36
Strike = 40
Risk-free interest rate = 6.000000 %
Dividend yield = 0.000000 %
Volatility = 20.000000 %


Method                             European      Bermudan      American      
Black-Scholes                      3.844308      N/A           N/A           
Black Vasicek Model                3.818577      N/A           N/A           
Heston semi-analytic               3.844306      N/A           N/A           
Bates semi-analytic                3.844306      N/A           N/A           
Barone-Adesi/Whaley                N/A           N/A           4.459628      
Bjerksund/Stensland                N/A           N/A           4.453064      
QD+ fixed-point (fast)             N/A           N/A           N/A           
QD+ fixed-point (accurate)         N/A           N/A           N/A           
QD+ fixed-point (high precision)   N/A           N/A           N/A           
Integral                           3.844309      N/A           N/A           
Finite differences                 3.844330      4.360765      4.486113      
Binomial Jarrow-Rudd               3.844132      4.361174      4.486552      
Binomial Cox-Ross-Rubinstein       3.843504      4.360861      4.486415      
Additive equiprobabilities         3.836911      4.354455      4.480097      
Binomial Trigeorgis                3.843557      4.360909      4.486461      
Binomial Tian                      3.844171      4.361176      4.486413      
Binomial Leisen-Reimer             3.844308      4.360713      4.486076      
Binomial Joshi                     3.844308      4.360713      4.486076      
MC (crude)                         3.834522      N/A           N/A           
QMC (Sobol)                        3.844613      N/A           N/A           
MC (Longstaff Schwartz)            N/A           N/A           4.456935      
```

`diff` of the native and wasm-gc outputs is empty.

## Comparison with QuantLib-Python 1.44

Tolerance in `main_wbtest.mbt`: relative 1e-12 for every checked cell. Every cell agrees to
6e-15 or better (including the Monte Carlo rows), so the 1e-8 target for analytic engines is met
with room to spare.

Full precision, moonquant (native) against QuantLib-Python; "rel" is the relative difference.

| Method | Column | moonquant | QuantLib 1.44 | rel |
| --- | --- | --- | --- | --- |
| Black-Scholes | European | 3.8443077915968398 | 3.8443077915968398 | 0 |
| Black Vasicek Model | European | 3.8185774042277814 | 3.8185774042277814 | 0 |
| Heston semi-analytic | European | 3.8443063568827234 | 3.8443063568827243 | 2.3e-16 |
| Bates semi-analytic | European | 3.8443063568862783 | 3.844306356886257 | 5.5e-15 |
| Barone-Adesi/Whaley | American | 4.459627613776478 | 4.459627613776478 | 0 |
| Bjerksund/Stensland | American | 4.453064175103174 | 4.453064175103183 | 2.0e-15 |
| Integral | European | 3.844308774077901 | 3.844308774077901 | 0 |
| Finite differences | European | 3.8443298991007535 | 3.8443298991007424 | 2.9e-15 |
| Finite differences | Bermudan | 4.360764889945251 | 4.360764889945254 | 6.1e-16 |
| Finite differences | American | 4.48611327264065 | 4.48611327264065 | 0 |
| Binomial Jarrow-Rudd | European | 3.8441316386402553 | 3.8441316386402535 | 4.6e-16 |
| Binomial Jarrow-Rudd | Bermudan | 4.361173712682995 | 4.361173712682995 | 0 |
| Binomial Jarrow-Rudd | American | 4.486552440905257 | 4.486552440905257 | 0 |
| Binomial CRR | European | 3.8435044332952364 | 3.8435044332952364 | 0 |
| Binomial CRR | Bermudan | 4.360861183629239 | 4.360861183629239 | 0 |
| Binomial CRR | American | 4.48641520792798 | 4.48641520792798 | 0 |
| Additive equiprobabilities | European | 3.836910729024652 | 3.83691072902465 | 4.6e-16 |
| Additive equiprobabilities | Bermudan | 4.354454804199524 | 4.354454804199524 | 0 |
| Additive equiprobabilities | American | 4.480097494459692 | 4.480097494459692 | 0 |
| Binomial Trigeorgis | European | 3.843556981971868 | 3.843556981971868 | 0 |
| Binomial Trigeorgis | Bermudan | 4.360909275428335 | 4.360909275428335 | 0 |
| Binomial Trigeorgis | American | 4.486461065154719 | 4.486461065154719 | 0 |
| Binomial Tian | European | 3.8441708054994206 | 3.8441708054994206 | 0 |
| Binomial Tian | Bermudan | 4.361175558617709 | 4.361175558617709 | 0 |
| Binomial Tian | American | 4.486413137503498 | 4.4864131375035 | 4.0e-16 |
| Binomial Leisen-Reimer | European | 3.844307579009827 | 3.844307579009827 | 0 |
| Binomial Leisen-Reimer | Bermudan | 4.3607126828291465 | 4.3607126828291465 | 0 |
| Binomial Leisen-Reimer | American | 4.486075617339901 | 4.486075617339901 | 0 |
| Binomial Joshi | European | 3.8443077916011625 | 3.8443077916011625 | 0 |
| Binomial Joshi | Bermudan | 4.360712857342529 | 4.360712857342529 | 0 |
| Binomial Joshi | American | 4.486075780598469 | 4.486075780598471 | 4.0e-16 |
| MC (crude), seed 42 | European | 3.8345223686768715 | 3.8345223686768715 | 0 |
| QMC (Sobol), 2^15 samples | European | 3.8446126458842618 | 3.8446126458842613 | 1.2e-16 |
| MC (Longstaff Schwartz), seed 42 | American | 4.456934814090726 | 4.456934814090726 | 0 |

The Monte Carlo rows match QuantLib to the last digit with the original seed and step counts,
so the Mersenne Twister, inverse-normal, Sobol generator and Longstaff-Schwartz regression
are bit-for-bit compatible here.

For reference, QuantLib-Python 1.44 also gives the three QD+ rows
(American): fast 4.486616788781419, accurate 4.486669352591337,
high precision 4.4866744190271275.

## Rows that are not ported (printed as N/A)

- `QD+ fixed-point (fast / accurate / high precision)`: `QdFpAmericanEngine` does not exist in moonquant
  (no `qdfp` anywhere under `ql/`). Only `QdPlusAmericanEngine`
  (`ql/pricingengines/vanilla_american_approx/qdplusamericanengine.mbt`) is ported, and the C++ example
  does not use it. The three rows print N/A in every column, the QuantLib values are listed above.

## History

An early version of this example printed 3.414584 for the Bates row: the Bates engine was wrong
whenever the risk-free rate differed from the dividend yield. That is fixed, and the row is now
asserted in `main_wbtest.mbt` like the others.

## Other notes

- Date and number formatting reproduces `std::fixed` with the default precision of 6 for the table,
  `io::rate` / `io::volatility` for the inputs and `May 17th, 1999` for dates, as the C++ program does.
- A cold `moon run` on seeta takes about 50 s, almost all of it compiling the library.
