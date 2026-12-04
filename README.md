# moonquant

Quantitative finance for [MoonBit](https://www.moonbitlang.com/).

moonquant is a single MoonBit module with three parts:

- **Core**: a port of [QuantLib](https://www.quantlib.org/) v1.44 — dates and calendars, interest-rate curves, cash flows, bonds, options, pricing engines, models, and the numerical methods underneath them. The package structure follows QuantLib, and QuantLib's own test suite is ported case by case.
- **Facade** (`quant`): an idiomatic MoonBit API on top of the core, so that common jobs — pricing a bond, pricing an option, bootstrapping a curve, solving for implied volatility — take a line or two.
- **Extensions**:
  - `ta`: technical indicators (TA-Lib), with streaming variants.
  - `tsa`: time-series models — ARIMA / SARIMAX / ETS and the GARCH family.
  - `perf`: performance and risk metrics and reports.
  - `backtest`: an event-driven backtesting engine.

> **Status: early development.** The repository is being built up in the open; the roadmap below shows what exists today. APIs will change until the first release.

## Why

MoonBit compiles to WebAssembly, JavaScript and native code. A complete, tested quantitative-finance library lets the same pricing and analytics code run in the browser, on the server and on the command line, without bindings to a C++ library.

## How correctness is checked

Every number has a source:

1. **Ported tests** — QuantLib's test suite (1,896 test cases in v1.44), ported with the original reference values and tolerances.
2. **Golden data** — reference outputs generated from QuantLib-Python 1.44, TA-Lib, statsmodels, arch and empyrical. The generator scripts live in `oracle/` so anyone can reproduce the data.
3. **Property tests** — invariants such as put–call parity and no-arbitrage bounds.

Tolerances are never loosened to make a test pass.

## Roadmap

| Stage | Scope |
| --- | --- |
| Foundation | errors, observers, settings, dates, calendars, day counters, math basics, test kit |
| Core | term structures, cash flows, instruments, pricing engines, models, numerical methods |
| Extensions | `ta`, `tsa`, `perf`, `backtest`, facade, examples, browser demo |

Progress is tracked in Issues and pull requests.

## License and attribution

moonquant is released under the BSD 3-Clause License, the same license as QuantLib.

Code ported from QuantLib keeps the original copyright notices in each file, and the full notices of QuantLib and the other projects used as references are collected in `THIRD_PARTY_NOTICES.md`. moonquant is an independent project and is not endorsed by the QuantLib project.

---

## 中文简介

moonquant 是 MoonBit 上的量化金融库，一个模块，三部分：

- **内核**：完整移植 QuantLib v1.44，包结构照原版，原版测试逐条移植。
- **门面**：MoonBit 风格的易用接口，债券定价、期权定价、曲线自举、隐含波动率这类常见任务一两行写完。
- **扩展**：技术指标 `ta`、时间序列 `tsa`、绩效分析 `perf`、事件驱动回测 `backtest`。

每个数值都有来源：原版测试的参考值、由 QuantLib-Python 等参考实现生成的金标数据（生成脚本公开），以及性质测试。项目处于早期开发阶段，进度见 Issues 和 PR。
