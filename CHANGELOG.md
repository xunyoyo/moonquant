# Changelog

## 0.1.0 (unreleased)

First release. Figures are for commit `eb35eed` and are counted from the repository (method in `docs/contest/current.md`); the examples are not in that commit and are added by later ones.

### Added

- **Core library under `ql/`: 155 MoonBit packages**, about 464,000 lines of non-test source in 1,162 `.mbt` files.
  - Foundations: error type and numeric basics (`base`), observers, handles, lazy objects and global settings such as the evaluation date (`observe`), quotes (`quotes`). Recalculation is pull-based: a changed input invalidates its dependents and the next read recomputes them (`docs/adr/0001-pull-based-invalidation.md`).
  - Time (`time`): dates, periods, frequencies, business-day conventions, calendars, day counters, schedules.
  - Mathematics (`math`): arrays and matrices with decompositions, interpolation, one-dimensional solvers, integration, optimization, ODE solvers, distributions, statistics, random and low-discrepancy sequences, copulas, FFT.
  - Rates and curves (`curvebase`, `termstructures`, `indexes`, `cashflows`): interest rates and compounding; flat, zero, discount, forward and piecewise bootstrapped yield curves; credit and inflation curves; volatility surfaces and smile sections; Ibor, swap, inflation and equity indexes; coupons, legs and coupon pricers including CMS.
  - Instruments and pricing (`valuation`, `instruments`, `pricingengines`): bonds, swaps, options, caps and floors, forwards, credit instruments and convertibles; analytic, lattice, finite-difference and Monte Carlo engines for vanilla, American, barrier, Asian, lookback, cliquet, basket, quanto and swaption products; implied volatility.
  - Models and methods (`processes`, `models`, `methods`, `lattice`, `legacy`): stochastic processes, short-rate, equity (Heston, Bates, GJR-GARCH) and market models; finite differences, lattices, Monte Carlo.
  - Currencies and money (`currency`, `currencies`, `money`), fixings and time series (`fixings`), data parsers (`utilities`).
  - `experimental`: 25 packages with newer and less common products and models.
- **2,305 tests** in `ql/`, `qltest/` and `internal/` (`test "` blocks in tracked `.mbt` files). 1,046 of them are named after cases of the reference test suite of an established quantitative-finance library and keep its reference values and tolerances. Tolerances are not loosened to pass.
- Examples: `examples/bonds`, `examples/equity_option` and `examples/fra`, runnable on `native` and `wasm-gc`, each with a `REFERENCE.md` that records the comparison against reference numbers.
- `internal/testkit`: golden-value assertions and test helpers.
- `scripts/check_readme.py`: compiles and runs every code block of `README.md` on `native` and `wasm-gc` and compares the printed output.
- Package metadata for mooncakes in `moon.mod` (description, license `BSD-3-Clause`, repository, keywords, readme) and a `.moonignore` that keeps repository-only material out of the published package.

### Known limits

- Higher-level packages are not part of this release: the `quant` facade, `ta`, `tsa`, `perf`, `backtest`.
- APIs may change between 0.x releases.
