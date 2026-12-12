# moonquant

Quantitative finance for [MoonBit](https://www.moonbitlang.com/): dates and calendars, interest-rate curves, cash flows, bonds, options, pricing engines, models and numerical methods, in one module, written in MoonBit with no bindings to C or C++.

> **Status: version 0.1.0, early release.** The core described below exists and is tested. Higher-level packages that are listed under [Roadmap](#roadmap) do not exist yet. Public APIs may change between 0.x releases.

## Why

MoonBit compiles to WebAssembly (`wasm-gc`), JavaScript and native code. A library written in MoonBit lets the same pricing and analytics code run in the browser, on a server and on the command line, with a single source tree.

## Install

```sh
moon add xunyoyo/moonquant
```

Then import the packages you need in your `moon.pkg`. Package paths start with `xunyoyo/moonquant/ql/`; the list of packages is under [Modules](#modules).

## Quick start

Each program below is a complete `main` package. They all use the same imports, so one `moon.pkg` is enough for the three of them (every block in this README is compiled and run by [`scripts/check_readme.py`](https://github.com/xunyoyo/moonquant/blob/main/scripts/check_readme.py), see [Tests](#tests-and-reference-data)):

```moonpkg
import {
  "xunyoyo/moonquant/ql/curvebase",
  "xunyoyo/moonquant/ql/instruments/bonds",
  "xunyoyo/moonquant/ql/instruments/options",
  "xunyoyo/moonquant/ql/observe",
  "xunyoyo/moonquant/ql/pricingengines/vanilla_analytic",
  "xunyoyo/moonquant/ql/quotes",
  "xunyoyo/moonquant/ql/termstructures/yield",
  "xunyoyo/moonquant/ql/time",
  "xunyoyo/moonquant/ql/time/calendars",
  "xunyoyo/moonquant/ql/time/daycounters",
  "xunyoyo/moonquant/ql/time/schedules",
}
```

### A European option under Black-Scholes

A one-year at-the-money call: spot 100, strike 100, risk-free rate 5%, dividend yield 2%, volatility 20%.

```moonbit
fn main {
  let today = @time.Date::new(2025, 1, 2)
  let expiry = @time.Date::new(2026, 1, 2)
  @observe.Settings::set(evaluation_date=Some(today))
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let spot = @quotes.SimpleQuote::new(Some(100.0))
  let risk_free = @yield.FlatForward::with_rate(today, 0.05, day_counter)
  let dividends = @yield.FlatForward::with_rate(today, 0.02, day_counter)
  let engine = @vanilla_analytic.analytic_european_engine(
    spot, risk_free, dividends, 0.20,
  )
  let option = @options.EuropeanOption::new(
    { option_type: Call, strike: 100.0, expiry },
    engine,
  )
  println("European call NPV: \{option.npv()}")

  // Quotes are live: move the spot and the same option reprices.
  spot.set_value(105.0)
  println("after spot 105:     \{option.npv()}")
}
```

```output
European call NPV: 9.227005508154054
after spot 105:     12.38849178159759
```

Prices follow their inputs: `spot.set_value(...)` invalidates the option, and the next `option.npv()` recomputes it. Anything that did not depend on the spot is not recomputed.

### A fixed-rate bond

A five-year 5% semiannual bond issued on 2024-07-15, discounted on a flat 4% curve.

```moonbit
fn main {
  let today = @time.Date::new(2025, 1, 2)
  @observe.Settings::set(evaluation_date=Some(today))

  // 5-year 5% semiannual bond issued on 2024-07-15, face value 100.
  let target : &@time.CalendarImpl = @calendars.TARGET::new()
  let calendar = @time.Calendar::new(implementation=Some(target))
  let schedule = @schedules.Schedule::new(
    @time.Date::new(2024, 7, 15),
    @time.Date::new(2029, 7, 15),
    @time.Period::new(6, @time.Months),
    calendar,
    @time.Unadjusted,
    @time.Unadjusted,
    @time.Backward,
    false,
  )
  let day_counter = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
  let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
    1,
    100.0,
    schedule,
    [0.05],
    day_counter,
    payment_convention=@time.ModifiedFollowing,
  )

  // Discount at a flat 4% curve.
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today,
    0.04,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let discount_curve = @observe.Handle::new(fn(c : &@yield.YieldTermStructure) {
    @observe.Observable::node(c)
  })
  discount_curve.link_to(Some(curve))
  @bonds.set_bond_pricing_engine(
    bond,
    @bonds.DiscountingBondEngine::new(discount_curve~),
  )

  println("maturity: \{bond.maturity_date()}")
  println("clean price: \{bond.clean_price()}")
  println("dirty price: \{bond.dirty_price()}")
  let ytm = bond.yield_rate(day_counter, @curvebase.Compounded, @time.Semiannual)
  println("semiannual yield at the clean price: \{ytm}")
}
```

```output
maturity: July 15th, 2029
clean price: 103.9352371915779
dirty price: 106.26857052491124
semiannual yield at the clean price: 0.04038408162905544
```

The dirty price is the value at the settlement date (one business day after today) per 100 of face value; the difference to the clean price is the accrued interest, 2.3333 here (168 days of 30/360 at 5%).

### Discounting on a flat yield curve

```moonbit
fn main {
  let today = @time.Date::new(2025, 1, 2)
  let curve = @yield.FlatForward::with_rate(
    today,
    0.03,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let five_years = @time.Date::new(2030, 1, 2)
  println("discount factor to \{five_years}: \{curve.discount(five_years)}")
}
```

```output
discount factor to January 2nd, 2030: 0.8606372362108798
```

That is `exp(-0.03 * 1826 / 365)`: the rate is continuously compounded and the 1826 days between the two dates are measured Actual/365.

## Modules

Everything is under `ql/`. The top-level directories, with the number of MoonBit packages in each:

| Directory | Packages | Contents |
| --- | ---: | --- |
| `ql/base` | 1 | error type, numeric constants and basic types, data formatters |
| `ql/observe` | 1 | observers and observables, handles, lazy objects, global settings such as the evaluation date |
| `ql/time` | 5 | dates, periods, frequencies, business-day conventions; calendars (`calendars`), day counters (`daycounters`), schedules (`schedules`) |
| `ql/math` | 13 | arrays and matrices with decompositions, interpolation, one-dimensional solvers, integration, optimization, ODE solvers, distributions, statistics, random and low-discrepancy sequences, copulas, FFT |
| `ql/quotes` | 2 | market quotes: simple, derived, composite, delta-vol |
| `ql/curvebase` | 1 | interest rates and compounding, term-structure base, index manager |
| `ql/termstructures` | 19 | yield curves (flat, zero, discount, forward, piecewise bootstrapped), credit curves, inflation curves, volatility surfaces and smile sections, quanto curves |
| `ql/cashflows` | 5 | coupons and legs, coupon pricers, CMS pricers, inflation cash flows |
| `ql/indexes` | 4 | Ibor, swap, inflation and equity indexes |
| `ql/currency`, `ql/currencies`, `ql/money` | 3 | currency type, world currencies, money and exchange rates |
| `ql/fixings` | 1 | time series of fixings and prices, volatility-model helpers |
| `ql/valuation` | 1 | instrument and pricing-engine framework, exercise, payoffs |
| `ql/instruments` | 12 | bonds, swaps, options, caps and floors, forwards, credit, convertibles, builders |
| `ql/processes` | 8 | stochastic processes: equity (Black-Scholes family), interest-rate, Heston and hybrid, multi-factor |
| `ql/models` | 19 | short-rate models, equity models (Heston, Bates, GJR-GARCH), market models, volatility estimators |
| `ql/methods` | 8 | finite differences, lattices and trees, Monte Carlo |
| `ql/lattice` | 1 | discretized-asset and time-grid interfaces shared by the numerical methods |
| `ql/pricingengines` | 24 | analytic and numerical engines: vanilla (analytic, American approximations, Heston, Monte Carlo, PDE and lattice), barrier, Asian, lookback, cliquet, basket, quanto, swaption, cap/floor models, convertible, credit, inflation, implied volatility |
| `ql/legacy` | 1 | the older LIBOR market-model code |
| `ql/experimental` | 25 | newer and less common products and models: exotic options, credit, commodities, catastrophe bonds, callable bonds, FX, inflation, variance gamma, risk measures |
| `ql/utilities` | 1 | data parsers |

That is 155 packages in `ql/`. The module also has `internal/testkit` (test helpers, not public API) and the integration tests in `qltest/`.

## Examples

Runnable programs that print their results to standard output, each in its own package:

| Package | What it does |
| --- | --- |
| [`examples/bonds`](https://github.com/xunyoyo/moonquant/tree/main/examples/bonds) | bond pricing |
| [`examples/equity_option`](https://github.com/xunyoyo/moonquant/tree/main/examples/equity_option) | equity option pricing |
| [`examples/fra`](https://github.com/xunyoyo/moonquant/tree/main/examples/fra) | forward-rate agreement valuation |

Run them from a clone of this repository, on either backend:

```sh
moon run examples/bonds --target native
moon run examples/bonds --target wasm-gc
```

Each example directory has a `REFERENCE.md` with the reference numbers it was compared against and the comparison result.

## Tests and reference data

As of the commit this README was written against, the repository contains **2,305 tests** (counting `test "` blocks in the tracked `.mbt` files, in `ql/`, `qltest/` and `internal/`). Run them per package, for example:

```sh
moon test -p xunyoyo/moonquant/ql/time --target wasm-gc
```

Where the reference numbers come from:

- **Cases carried over from an established test suite.** 1,046 of the tests are named after a case in the reference test suite of an established quantitative-finance library (the name has the form `file.cpp::testCase`) and keep that case's reference values and tolerances, which come from published literature or from the reference library itself. That suite has 1,570 cases, so about two thirds are covered; the rest are not yet carried over. How the numbers were counted is written down in [`docs/contest/current.md`](https://github.com/xunyoyo/moonquant/blob/main/docs/contest/current.md).
- **Golden data.** Reference outputs generated by scripts in [`oracle/`](https://github.com/xunyoyo/moonquant/tree/main/oracle) (currently [`oracle/vertical_slice.py`](https://github.com/xunyoyo/moonquant/blob/main/oracle/vertical_slice.py)), so that they can be regenerated.

Tolerances are never loosened to make a test pass.

The code blocks in this README are checked too: [`scripts/check_readme.py`](https://github.com/xunyoyo/moonquant/blob/main/scripts/check_readme.py) extracts every `moonbit` block, builds each in a scratch package that depends on this module, runs it on the `native` and `wasm-gc` backends, and compares what it prints with the `output` block under it.

```sh
python3 scripts/check_readme.py
```

## Benchmarks / 性能与安全

Measured on an Intel Xeon Gold 6248 (single thread), moon 0.1.20261126, QuantLib-Python 1.44.
The table shows the scenarios listed and is not a statement about other workloads. Each number
is the median of 15 runs (CPU time of the benchmarking thread), interleaved with the reference
implementations; before timing, every run checks that all implementations produce bit-identical
results.

| Scenario | moonquant native | QuantLib-Python\* | pure Python |
| --- | ---: | ---: | ---: |
| 1M `black_formula` prices | 297 ms | 326 ms | 508 ms |
| 200k discount factors off a bootstrapped curve | 182 ms | 408 ms | |
| 20k clean prices of a 10-year fixed-rate bond | 45 ms | 93 ms | |
| 1M TARGET `is_business_day` calls | 78 ms | 2682 ms | 240 ms |
| 200k TARGET `advance` (5 business days) calls | 106 ms | 1383 ms | 346 ms |

\*QuantLib-Python is a C++ library used through its Python bindings, one call per operation;
the figures include the per-call binding overhead.

Beyond speed:

- **Typed errors.** Invalid inputs (negative volatility, bad dates, empty curves, checked
  index access) return a typed `QlError` instead of a silent `nan` or a negative "price".
- **Memory safety.** No dangling references: results never depend on freed temporaries.
- **Identical results on every back end.** `native`, `wasm-gc` and `js` produce bit-identical
  results on all 12 benchmark scenarios.
- **Small and fast to start.** A pricing program is 227 KiB as `wasm-gc`, or a 1 MiB native
  executable that depends only on libc and starts in under 1 ms.

Reproduce with `bench/run.sh` and `bench/extras.sh`; details in
[`bench/README.md`](https://github.com/xunyoyo/moonquant/blob/main/bench/README.md).

## Roadmap

Not in the repository yet:

| Planned | Scope |
| --- | --- |
| `quant` facade | a compact MoonBit API on top of `ql/` for common jobs: pricing a bond or an option, bootstrapping a curve, solving for implied volatility. The API draft is in [`docs/api/facade-draft.md`](https://github.com/xunyoyo/moonquant/blob/main/docs/api/facade-draft.md). |
| `ta` | technical indicators with streaming variants |
| `tsa` | time-series models: ARIMA / SARIMAX / ETS and the GARCH family |
| `perf` | performance and risk metrics and reports |
| `backtest` | an event-driven backtesting engine |
| browser demo | the pricing examples running on `wasm-gc` in a web page |

Progress is tracked in Issues and pull requests.

## License

moonquant is released under the BSD 3-Clause License (SPDX: `BSD-3-Clause`), see [`LICENSE`](https://github.com/xunyoyo/moonquant/blob/main/LICENSE). Third-party copyright notices are in [`THIRD_PARTY_NOTICES.md`](https://github.com/xunyoyo/moonquant/blob/main/THIRD_PARTY_NOTICES.md), and source files keep the copyright headers they came with.

---

## 中文简介

moonquant 是 MoonBit 上的量化金融库：日期与日历、利率曲线、现金流、债券、期权、定价引擎、模型和数值方法，一个模块，全部用 MoonBit 写成，不绑定 C/C++。

> **状态：0.1.0，早期版本。** 下面说的内核已经存在并有测试；[路线图](#路线图)里的上层包还没有。0.x 期间公开接口可能变化。

### 安装

```sh
moon add xunyoyo/moonquant
```

在自己的 `moon.pkg` 里导入需要的包，包路径以 `xunyoyo/moonquant/ql/` 开头。上文「Quick start」有三段可直接运行的程序：欧式期权解析定价、固定利率债券定价、平坦收益率曲线贴现，共用同一份 `moon.pkg` 导入表。

### 模块

全部在 `ql/` 下，共 155 个包：

- 基础：`base`（错误类型、常量）、`observe`（观察者、句柄、全局设置如估值日）、`time`（日期、日历、计息规则、日程）、`math`（线性代数、插值、求根、积分、优化、分布、统计、随机数与低差异序列）。
- 市场数据：`quotes`、`curvebase`、`termstructures`（收益率、信用、通胀、波动率曲线与曲面）、`indexes`、`currency`/`currencies`/`money`、`fixings`。
- 产品与现金流：`cashflows`、`instruments`（债券、互换、期权、利率上下限、远期、信用、可转债）、`valuation`（工具与定价引擎框架）。
- 模型与方法：`processes`、`models`（短期利率、Heston/Bates、市场模型）、`methods`（有限差分、格点、蒙特卡洛）、`lattice`、`pricingengines`（解析与数值定价引擎）、`legacy`、`experimental`（较新或较少见的产品与模型）、`utilities`。

### 示例

[`examples/bonds`](https://github.com/xunyoyo/moonquant/tree/main/examples/bonds)、[`examples/equity_option`](https://github.com/xunyoyo/moonquant/tree/main/examples/equity_option)、[`examples/fra`](https://github.com/xunyoyo/moonquant/tree/main/examples/fra) 三个可执行包，在仓库根目录用 `moon run examples/bonds --target native`（或 `--target wasm-gc`）运行；每个目录有 `REFERENCE.md`，记录参考数值和对比结果。

### 测试与参考数据

按本 README 所对应的提交统计，仓库有 **2,305 个测试**（`ql/`、`qltest/`、`internal/` 下已跟踪 `.mbt` 文件中的 `test "` 块）。参考数值的来源：

- 从成熟量化库的参考测试集沿用的用例：1,046 个测试以参考用例命名（形如 `file.cpp::testCase`），沿用其参考值和容差（来自公开文献或参考库本身）；该测试集共 1,570 个用例，约三分之二已覆盖。统计方法见 [`docs/contest/current.md`](https://github.com/xunyoyo/moonquant/blob/main/docs/contest/current.md)。
- 金标数据：由 [`oracle/`](https://github.com/xunyoyo/moonquant/tree/main/oracle) 里的脚本生成（目前是 [`oracle/vertical_slice.py`](https://github.com/xunyoyo/moonquant/blob/main/oracle/vertical_slice.py)），可重新生成。

容差从不为让测试通过而放宽。README 里的全部代码块由 [`scripts/check_readme.py`](https://github.com/xunyoyo/moonquant/blob/main/scripts/check_readme.py) 抽取，逐块在 `native` 和 `wasm-gc` 上编译运行，并与块下方的 `output` 对比。

### Benchmarks / 性能与安全

测试机：Intel Xeon Gold 6248，单线程，moon 0.1.20261126，QuantLib-Python 1.44。下表只展示所列场景，不代表其他负载。每个数字是 15 次运行的中位数（基准线程的 CPU 时间），与对照实现交替运行；计时前每次都核对所有实现的结果逐位一致。

| 场景 | moonquant native | QuantLib-Python\* | 纯 Python |
| --- | ---: | ---: | ---: |
| 100 万次 `black_formula` 定价 | 297 ms | 326 ms | 508 ms |
| 20 万次自举曲线折现因子 | 182 ms | 408 ms | |
| 2 万次 10 年期固定利率债券净价 | 45 ms | 93 ms | |
| 100 万次 TARGET `is_business_day` | 78 ms | 2682 ms | 240 ms |
| 20 万次 TARGET `advance`（推进 5 个营业日） | 106 ms | 1383 ms | 346 ms |

\*QuantLib-Python 是 C++ 库的 Python 绑定，逐次调用，数字含每次调用的绑定开销。

速度之外：

- **带类型的错误**：负波动率、非法日期、空曲线、带检查的越界访问等错误输入，返回带类型的 `QlError`，而不是悄悄给出 `nan` 或负的「价格」。
- **内存安全**：没有悬空引用，结果不会依赖已释放的临时对象。
- **各后端结果一致**：`native`、`wasm-gc`、`js` 三个后端在 12 个基准场景上结果逐位一致。
- **体积小、启动快**：一个定价程序编译成 `wasm-gc` 为 227 KiB；native 可执行文件约 1 MiB，只依赖 libc，冷启动不到 1 ms。

复现：`bench/run.sh`、`bench/extras.sh`，详见 [`bench/README.md`](https://github.com/xunyoyo/moonquant/blob/main/bench/README.md)。

### 路线图

尚未进入仓库：`quant` 门面（债券/期权定价、曲线自举、隐含波动率的简洁接口，草案见 [`docs/api/facade-draft.md`](https://github.com/xunyoyo/moonquant/blob/main/docs/api/facade-draft.md)）、`ta`（技术指标）、`tsa`（ARIMA/SARIMAX/ETS、GARCH 系列）、`perf`（绩效与风险指标）、`backtest`（事件驱动回测）、浏览器演示。进度见 Issues 和 PR。

### 许可证

BSD 3-Clause（`BSD-3-Clause`），见 [`LICENSE`](https://github.com/xunyoyo/moonquant/blob/main/LICENSE)。第三方版权声明见 [`THIRD_PARTY_NOTICES.md`](https://github.com/xunyoyo/moonquant/blob/main/THIRD_PARTY_NOTICES.md)，源文件保留各自的版权头。
