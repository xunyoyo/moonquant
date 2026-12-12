# 参赛验收材料（当前版）

> 本文按 `config/milestones.toml` M1.4 的要求写：来源提交号、新增模块、测试数、示例、复现步骤。
> 写作口径：把项目当作 MoonBit 的量化金融库来描述，不强调其与其他库的关系；第三方来源问题集中放在末尾「待 cxw 确认」一节。

## 1. 来源提交号

| 项 | 值 |
| --- | --- |
| 来源提交 | `eb35eed93fc2bef1d5ff965b2f654c55fc8d7eb2`（`eb35eed`，2026-12-12，`feat(ql/experimental/inflation): port package implementation`） |
| 取得方式 | docs 写手起草时的 `origin/main`，worktree 基于它 |
| 待更新 | **主会话合并示例、门面草案、本文和 README 后，把本节提交号改成验收时的 `origin/main`。** 验收要求是「本文的提交号等于验收时的 origin/main」。下面第 3、4 节的数字也都是按 `eb35eed` 数的，合并后要重数一次（命令见第 7 节） |
| 版本 | `xunyoyo/moonquant` 0.1.0，`moon.mod` |

## 2. 新增模块

本文是第一版参赛材料，没有更早的版本可对比，所以这里列出 `eb35eed` 时仓库里的全部模块。`ql/` 共 155 个 MoonBit 包，另有 `internal/testkit`（测试辅助，不是公开接口）和 `qltest/` 下 7 个集成测试包。

| `ql/` 下目录 | 包数 | 内容 |
| --- | ---: | --- |
| `base` | 1 | 错误类型、常量、基础类型 |
| `observe` | 1 | 观察者、句柄、惰性对象、全局设置（估值日等） |
| `time` | 5 | 日期、期限、频率、日历、计息规则、日程 |
| `math` | 13 | 矩阵与分解、插值、求根、积分、优化、ODE、分布、统计、随机数与低差异序列、copula、FFT |
| `quotes` | 2 | 行情报价 |
| `curvebase` | 1 | 利率与复利、期限结构基类、指数管理 |
| `termstructures` | 19 | 收益率、信用、通胀、波动率曲线与曲面、quanto |
| `cashflows` | 5 | 息票、现金流腿、息票定价器、CMS 定价器、通胀现金流 |
| `indexes` | 4 | Ibor、互换、通胀、股票指数 |
| `currency` / `currencies` / `money` | 3 | 币种、各国货币、货币金额与汇率 |
| `fixings` | 1 | 定盘价与价格时间序列 |
| `valuation` | 1 | 工具与定价引擎框架、行权、收益函数 |
| `instruments` | 12 | 债券、互换、期权、利率上下限、远期、信用、可转债、构造器 |
| `processes` | 8 | 随机过程 |
| `models` | 19 | 短期利率、股权（Heston、Bates、GJR-GARCH）、市场模型、波动率估计 |
| `methods` | 8 | 有限差分、格点、蒙特卡洛 |
| `lattice` | 1 | 离散资产与时间网格接口 |
| `pricingengines` | 24 | 解析与数值定价引擎、隐含波动率 |
| `legacy` | 1 | 早期 LIBOR 市场模型 |
| `experimental` | 25 | 较新或较少见的产品与模型 |
| `utilities` | 1 | 数据解析 |
| 合计 | 155 | |

规模：非测试源码 1,162 个 `.mbt` 文件、约 463,700 行；测试文件 664 个、约 120,600 行。

还没有的东西（README 路线图里写明）：`quant` 门面、`ta`、`tsa`、`perf`、`backtest`、浏览器演示。

## 3. 测试数

按 `eb35eed` 统计：

| 口径 | 数量 |
| --- | ---: |
| `test "` 块总数（`git ls-files '*.mbt'` 里行首为 `test "` 的行） | **2,305** |
| 其中 `ql/` | 2,254 |
| 其中 `qltest/` 与 `internal/` | 51 |
| 其中以 `文件名.cpp::用例名` 命名、对应参考测试集用例的 | 1,049（去重后 1,047 个不同的「文件、用例」对） |
| 其中能在参考测试集源码里找到同名用例的（去重） | 1,046 |
| 参考测试集（v1.44）的用例总数 | 1,570（`test-suite/*.cpp` 共 191 个文件里的 `BOOST_AUTO_TEST_CASE`；其中 185 个文件含用例） |

怎么数的：

1. 本仓库的测试数：在已跟踪的 `.mbt` 文件里，数以 `test "` 开头的行。`_test.mbt` 与 `_wbtest.mbt` 文件里 2,301 个，普通源文件里 4 个。没有 `async test` 或不带名字的 `test`。
2. 参考测试集的用例数：对 `reference/QuantLib/test-suite/*.cpp`（v1.44）用正则 `BOOST_AUTO_TEST_CASE\(\s*(\w+)` 取「文件名、用例名」。这是 1,570 个；单纯数 `BOOST_AUTO_TEST_CASE` 字样是 1,575，多出的 5 处不是用例定义（注释或宏说明）。另有 3 处 `BOOST_DATA_TEST_CASE`、`BOOST_AUTO_TEST_CASE_TEMPLATE`、`BOOST_FIXTURE_TEST_CASE` 定义没有计入。
3. 沿用数：本仓库测试名形如 `period.cpp::testConvertToMonths` 的，取「文件名、用例名」，与第 2 步的集合求交，得 1,046。1,047 个去重后的命名里有 1 个（`event.cpp::hasOccurredDoesNotAnchorToday`）参考源码里没有，是本项目自己加的回归用例。
4. 这个数是下限：沿用的用例如果测试名没有按 `文件.cpp::用例` 写，不会被数到。覆盖约 1,046 / 1,570，三分之二。
5. 旧 README 里写过「1,896 个用例」，按源码重数对不上（只能数到 1,570，含上面 3 处其他宏也不到 1,896），旧数字的口径不明，已不再使用。

## 4. 示例

| 包 | 路径 |
| --- | --- |
| 债券定价 | `examples/bonds` |
| 股权期权定价 | `examples/equity_option` |
| 远期利率协议 | `examples/fra` |

每个包有 `REFERENCE.md`（参考数值、native 与 wasm-gc 输出、容差、逐项对比）。这三个包由别的写手做，合并后以其中的内容为准，本节待主会话核对。

## 5. README 检查

`scripts/check_readme.py` 抽取 `README.md` 里的 `moonbit` 代码块，在临时工作区（依赖本仓库）里逐块 `moon run`，在 native 和 wasm-gc 上各跑一遍，并与块下面的 `output` 对比。验收要求是「README 里的全部代码块经脚本抽取后逐块运行通过」，命令见第 7 节。

## 6. 工具链

- 验证用的 moon：`0.1.20261126 (ccd306a 2026-11-26)`，seeta 的 `~/.moon-moonquant/bin/moon`。
- cxw 的 Mac 上的 moon `0.1.20261105 (529ef8e 2026-11-05)` **编译不过本仓库**：`ql/time/calendar.mbt:278,294`（`SortedSet` 没有 `insert`）和 `ql/math/linear_algebra/matrix.mbt:170`（`Iter(...)` 不是公开构造器）报错，是这版 core 比较旧。复现要用不早于 0.1.20261126 的 moon。

## 7. 复现步骤（干净克隆）

```sh
git clone https://github.com/xunyoyo/moonquant.git
cd moonquant
git checkout <来源提交号>          # 第 1 节
moon version                       # 需要 0.1.20261126 或更新

# 1. 检查
moon check -j 8

# 2. 单包测试（全仓库测试较慢，需要时再跑 moon test -j 8）
moon test -p xunyoyo/moonquant/ql/time -j 8
moon test -p xunyoyo/moonquant/ql/instruments/bonds -j 8

# 3. 示例（两个后端）
moon run examples/bonds --target native -j 8
moon run examples/bonds --target wasm-gc -j 8
moon run examples/equity_option --target native -j 8
moon run examples/equity_option --target wasm-gc -j 8
moon run examples/fra --target native -j 8
moon run examples/fra --target wasm-gc -j 8

# 4. README 代码块
python3 scripts/check_readme.py

# 5. 上架预检（只打包，不发布）
moon package --list
```

统计测试数的命令（要在仓库根目录跑，第二条需要参考测试集目录 `$QL`）：

```sh
# 本仓库 test 块数
git ls-files '*.mbt' | xargs rg -c '^test "' | awk -F: '{s+=$2} END {print s}'

# 参考测试集用例数、沿用数
python3 - <<'PY'
import os, re, subprocess
QL = os.environ["QL"]  # 参考测试集的 test-suite 目录
mine = set()
for f in subprocess.run(["git", "ls-files", "*.mbt"], capture_output=True, text=True).stdout.split():
    for line in open(f, encoding="utf-8"):
        m = re.match(r'^test "([A-Za-z0-9_]+\.cpp)::([A-Za-z0-9_]+)', line)
        if m:
            mine.add(m.groups())
ref = set()
for fn in os.listdir(QL):
    if fn.endswith(".cpp"):
        text = open(os.path.join(QL, fn), encoding="utf-8", errors="replace").read()
        ref |= {(fn, m.group(1)) for m in re.finditer(r"BOOST_AUTO_TEST_CASE\(\s*(\w+)", text)}
print(len(ref), len(mine & ref))
PY
```

哪些步骤实际跑过，哪些没有：

| 步骤 | 状态 |
| --- | --- |
| README 代码块检查 | 在 seeta 上跑过，见 docs 写手汇报 |
| `moon package --list` | 在 seeta 上跑过：2,135 个文件，zip 8,557,860 字节（约 8.2 MiB），解压后 26,184,398 字节 |
| `moon publish --dry-run` | **没有走通。** cxw 的 Mac 已登录，但那里的 moon 0.1.20261105 编译不过本仓库（第 6 节），dry-run 在 `moon check` 一步就停；seeta 的 moon 能编译，但没有登录（`Registry login is required; run moon login`）。要么把 Mac 的 moon 升到 0.1.20261126 或更新，要么在 seeta 上登录，再跑一次 |
| `moon check`、全量 `moon test`、示例运行 | docs 写手没有跑；`moon check` 和示例由主会话在验收时跑 |
| 在「干净克隆」上走通 | 没有做，验收时由主会话在合并后的 `origin/main` 上做 |

## 8. 待 cxw 确认

1. **第三方代码来源的声明。** 项目内核按一个成熟的开源量化库的结构和接口实现，并沿用了它的参考测试集的用例名和参考数值。README、`moon.mod`、CHANGELOG 按 cxw 的要求不提这层关系，只写能力。但是：
   - `LICENSE` 是 BSD-3-Clause，`THIRD_PARTY_NOTICES.md` 和源文件头里保留了第三方版权声明，这是许可证要求，没有动。
   - 测试名里的 `文件名.cpp::用例名`、`oracle/` 里的脚本、示例的 `REFERENCE.md`（要写参考数值的来源和 C++ 示例的行号）会自然带出来源，不是 README 能完全藏住的。
   - **比赛规则如果要求声明第三方代码来源，需要 cxw 决定怎么写。** 这一节和第 3 节第 2、3 点里提到的参考测试集，是本文里唯一写明来源的地方，交材料前请 cxw 看一遍。
2. 提交号、测试数、示例清单在合并后需要主会话更新（第 1、3、4 节）。
3. 路线图里的 `quant`、`ta`、`tsa`、`perf`、`backtest` 要不要在参赛材料里列出，还是只写已有部分。README 现在列为「尚未进入仓库」。
