# moonquant benchmarks

This directory holds the benchmark suite behind the "Benchmarks" section of the
top-level README: a MoonBit benchmark program, reference implementations in
Python, and the scripts that run both and check the numbers before comparing
times.

Everything here is reproducible with two commands (see [Reproducing](#reproducing)).
The tables below show the scenarios listed in them and nothing else; they are
not a statement about other workloads.

## What is compared

| | what it is |
| --- | --- |
| **moonquant** | this library, MoonBit `native` back end (release build), called in a plain loop, one operation per call |
| **QuantLib-Python** | QuantLib 1.44, a C++ implementation, used through its Python bindings (`pip install QuantLib==1.44`), one call per operation from a Python loop |
| **pure Python** | hand-written scalar Python, standard library only; used where the task is simple enough to write by hand (Black formula, TARGET calendar) |

Read the QuantLib-Python column for what it is: the cost of a call from Python
into a C++ library, **including the Python-to-C++ binding overhead of every
call**. It is the way most people use QuantLib from a script, and it is a
different thing from comparing C++ with MoonBit. Vectorised NumPy batch routines
are another execution model (one call for a whole array) and are not part of
these tables.

## Speed

Machine: Intel Xeon Gold 6248 @ 2.50 GHz, 80 logical CPUs, Linux 5.15, a virtual
machine shared with other jobs. moon 0.1.20261126, Python 3.12.3,
QuantLib-Python 1.44. Every number is single threaded.

How the numbers are taken:

- Time is the **CPU time of the benchmarking thread** (`CLOCK_THREAD_CPUTIME_ID`
  in MoonBit, `time.thread_time()` in Python), not wall time, because the host
  is shared (see [Method](#method)).
- Each cell is the **median of 15 timed runs** after 2 untimed warm-up runs.
  The minimum is within 4 % of the median in every cell below.
- The runs are **interleaved**: 5 rounds, in each round every implementation
  runs every scenario as its own short process (3 timed runs), and the 15 samples
  of a cell are pooled over the rounds, so all implementations see the same mix
  of quiet and busy periods.
- Inputs are identical for every implementation (deterministic grids defined in
  `s_formula.mbt`, `s_curve_bond.mbt`, `s_date_linalg.mbt` and the matching
  Python files).
- **Numbers are checked first.** Each run returns the sum of everything it
  computed, and `compare.py` prints how far each implementation's sum is from
  moonquant's. In every row below the sums are **bit-for-bit identical**
  (relative difference 0), so each implementation did the same work and got the
  same answer.

Results (`bench/run.sh`, median ms for one run of the work shown; ratio = other / moonquant):

| scenario (work per run) | moonquant | QuantLib-Python | ratio | pure Python | ratio |
| --- | ---: | ---: | ---: | ---: | ---: |
| `bs_formula`: 1,000,000 Black-formula option prices (`black_formula`) | 296.9 | 325.7 | 1.10x | 507.8 | 1.71x |
| `curve_lookup`: 200,000 discount factors read off a bootstrapped yield curve | 181.6 | 407.5 | 2.24x | | |
| `bond_price`: 20,000 clean prices of a 10-year annual fixed-rate bond from a yield | 45.5 | 93.0 | 2.04x | | |
| `date_bizday`: 1,000,000 `is_business_day` calls on the TARGET calendar | 77.8 | 2681.7 | 34.5x | 240.4 | 3.09x |
| `date_advance`: 200,000 `advance(date, 5 business days)` on the TARGET calendar | 105.8 | 1382.9 | 13.1x | 346.2 | 3.27x |

Notes on the rows:

- The `bs_formula` gap to QuantLib-Python is small (about 10 %); the date rows
  are large mostly because a calendar call is so cheap that the Python binding
  dominates the QuantLib-Python time.
- The pure-Python date code is a hand-written TARGET calendar for the years
  2000-2029 only; it checks the answers but is not a general calendar.
- Blank cells: no comparable hand-written implementation was run for that row.

## Safety

Every case below is run by `bench/extras.sh`, which prints the table.

### Invalid inputs return typed, catchable errors

`moonquant` raises `QlError` (a MoonBit error value that the caller can match on
or let propagate). The same inputs give:

| input | moonquant | QuantLib-Python | NumPy / SciPy (hand-written formula) |
| --- | --- | --- | --- |
| Black formula with negative standard deviation | `QlError.Requirement: stdDev must be non-negative` | `RuntimeError` (same message) | returns **-7.9656** (a negative option price, no error) |
| negative strike | `QlError.Requirement` | `RuntimeError` | returns `nan` |
| `nan` forward | `QlError.Requirement: forward + displacement must be positive` | `RuntimeError` | returns `nan` |
| implied volatility of a price below intrinsic value | `QlError.Requirement: negative price implied by put-call parity` | `RuntimeError` | `ValueError` from the root finder |
| 30 February | `QlError.Requirement: day is outside the month` | `RuntimeError` | `ValueError` |
| yield curve with no instruments | `QlError.Requirement: no bootstrap helpers given` | `RuntimeError` | |
| discount factor past the end of a bootstrapped curve | `QlError.Requirement: time (10) is past max curve time (...)` | `RuntimeError` | |
| discount factor before the curve's reference date | `QlError.Requirement: negative time (...) given` | `RuntimeError` | |
| `get_checked(5, 5)` on a 2x2 matrix | `QlError.Requirement: matrix index out of bounds` | `IndexError` | `IndexError` |

Against QuantLib-Python the behaviour is equivalent: both reject the input with
an error that carries the same reason. What moonquant adds is that the error is
a typed value that most signatures declare (`raise QlError`) rather than an
exception that can come from anywhere, and that all of these cases behave the
same on the native, wasm-gc and js back ends (the table printed by `extras.sh`
has a column that checks it).

### Memory safety

MoonBit has no null pointers (absence is `Option`), no manual memory management,
no pointer arithmetic and no uninitialised variables; array and matrix accesses
are bounds-checked. These are properties of the language, not something the
library has to get right case by case. Two demonstrations you can run:

- **Out-of-range index.** `array_raw_oob` and `matrix_raw_oob` index far past the
  end of an array and a matrix. The native program stops at once with exit
  status 134 and the message `array index out of bounds`; it never reads
  neighbouring memory. (The checked accessors `get_checked` return a `QlError`
  instead, as in the table above.)
- **Temporary object.** `svd_temporary` reads the singular values of a
  temporary SVD object. In moonquant they are correct (sum 5 for
  `[[2,1],[1,3]]`). In QuantLib-Python 1.44,
  `sum(ql.SVD(m).singularValues())` reads memory that has already been freed and
  returns garbage that changes from run to run (for example `-9.75e-190`,
  `-7.64e+221`). The expression is valid Python; the defect is a dangling
  reference inside the C++ bindings.

### Same answer on every back end

The same program was run on `native`, `wasm-gc` (moonrun) and `js` (Node 22).
For each of the twelve scenarios in this suite the sum of all outputs
(between 20 and 1,000,000 numbers per scenario, covering formulas, trees, Monte
Carlo, curve bootstrapping, bond solvers, calendars and linear algebra) has the
**same 64-bit pattern on all three back ends**: zero ulp difference.
`extras.sh` prints the bit patterns.

## Deployment

A program that prices an option with the Black formula, bootstraps a curve and
runs an option engine (`bench/safety`), release build:

| artefact | size | gzip -9 | needs |
| --- | ---: | ---: | --- |
| native executable | 1.07 MiB | 389 KiB | libc, libm only |
| `wasm-gc` module | 227 KiB | 85 KiB | a WasmGC runtime (V8 / moonrun) |
| JavaScript bundle | 1.09 MiB | 118 KiB | any JavaScript engine, no packages |

For comparison, `pip install QuantLib==1.44` downloads a 20.1 MiB wheel and
installs 44.9 MiB, and it needs a Python interpreter.

Cold start: wall time from process creation until the first option price has been
printed and the process has exited, median of 30 runs on the same machine:

| | cold start |
| --- | ---: |
| moonquant native executable | 0.8 ms |
| moonquant `wasm-gc` module under `moonrun` | 13.0 ms |
| moonquant JavaScript bundle under Node 22 | 49.6 ms |
| `python -c pass` (interpreter alone) | 11.1 ms |
| Python + `import QuantLib` + one price | 112 ms |
| Python + `import numpy, scipy.special` + one evaluation | 618 ms |

## Method

- `main.mbt`: harness; `s_formula.mbt`, `s_equity.mbt`, `s_curve_bond.mbt`,
  `s_date_linalg.mbt`: scenarios; `clock_*.mbt`, `clock_stub.c`: timers.
  Each scenario builds its inputs once, outside the timed region, and returns a
  checksum.
- `python/ql_bench.py`, `python/pure_bench.py`: the same scenarios with the
  reference implementations; `python/common.py` holds the shared inputs and the
  timing helper. All inputs are built from integers and exactly rounded
  operations only (no `exp`/`log` in the input generators), so every language
  starts from the same doubles.
- `driver.py`: runs the rounds described above and pools the samples.
- `compare.py`: checks the checksums against moonquant, then prints times and ratios.
- `safety/`, `python/safety_py.py`, `python/safety_table.py`, `consistency.py`,
  `coldstart.py`, `extras.sh`: the safety, consistency and deployment evidence.

Why CPU time and interleaving: the machine the numbers come from is a virtual
machine whose CPU quota (cgroup `cpu.max`, 10 CPUs) is shared with other jobs
and was throttled in most scheduling periods while these numbers were
taken. Wall-clock time under those conditions mostly measures the neighbours.
Thread CPU time removes the time spent waiting for the quota, and interleaving
spreads the remaining load differences (for example hyper-threading neighbours)
evenly over all implementations. On a quiet machine the same commands give the
same ratios to within a few percent.

The `wasm-gc` and `js` back ends are not timed in the tables above: the wasm-gc
host (`moonrun`) only provides a wall clock, which is unreliable on a shared
machine, so the back-end comparison here is about identical results and size,
not speed.

## Reproducing

```bash
bench/run.sh [output-dir]      # speed tables: builds, runs interleaved rounds, checks numbers, prints tables
bench/extras.sh [output-dir]   # error inputs, back-end consistency, sizes, cold start
```

Requirements: `moon` 0.1.20261126, Python 3.10+ with `venv`, a C compiler,
Node 20+ (for the `js` back end in `extras.sh`), network access on the first run
(the scripts create a virtual environment and install `QuantLib==1.44`, `numpy`
and `scipy`). Environment overrides are listed at the top of each script.
`bench/run.sh` takes a few minutes; set `ROUNDS` and `SAMPLES` to change the
repetitions. Results are written to the output directory together with an
`env.txt` that records the CPU, versions and the host's CPU throttling counters.

## 中文简介

本目录是 moonquant 的基准测试套件：MoonBit 基准程序、Python 对照实现、以及一键复现脚本。
速度表只列出上面表格中的场景，对照对象是 QuantLib-Python（C++ 实现的 Python 绑定，含每次调用的
绑定开销）和手写的纯 Python 标量代码；每个数字都先核对各实现的校验和逐位一致，再比较时间。
时间取线程 CPU 时间的中位数（15 次），各实现交替运行以抵消共享主机上的负载波动。
安全性部分给出了错误输入的行为对照、越界访问与悬空引用的演示，以及 native / wasm-gc / js
三个后端结果逐位一致的检查；部署部分给出产物体积和冷启动时间。复现命令见上文 Reproducing。
