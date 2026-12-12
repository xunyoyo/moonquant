# 门面 `quant` 接口草案（已确认，v0 草案）

> 状态：已确认（v0 草案），供门面 v1 实现。
> 基线：`origin/main` eb35eed。内核名字和签名都核对过各包的 `pkg.generated.mbti`。
> 本文的代码是草案，**没有编译过**，类型和函数名以「第 2 节、第 3 节」为准。
> 设计原则：日期显式、标签参数、结果是记录、统一错误类型 `QuantError`、`.mbti` 冻结后改动走决策记录。

## 1. 定位和范围

- 目标：常见任务一两行写完。覆盖债券定价、期权定价、曲线构建、隐含波动率、日期日历。
- 门面只依赖内核 `ql/*`（门禁 G9 允许）。内核接口不承诺稳定，门面的 `.mbti` 冻结后改动走决策记录。
- v1 不做：奇异期权、利率衍生品（互换、上限下限、互换期权）、波动率曲面、多曲线。放进 v2 以后。
- 映射写法：`包路径::函数`，包路径省略模块前缀 `xunyoyo/moonquant/`。查不到的标「内核缺失」，汇总见第 6 节。

## 2. 统一约定

### 2.1 包和导入

- 门面是单个包 `xunyoyo/moonquant/quant`，用户写 `@quant.xxx`。是否拆子包见第 7 节 Q1。
- `pub using` 可用（内核有 135 处在用，如 `ql/currencies`），所以门面可以重导出内核类型：
  `Date`、`Period`、`Calendar`、`DayCounter`、`Frequency`、`BusinessDayConvention`、`OptionType`（构造子 `Call`/`Put`）。
- 门面自己的类型：`Curve`、`Bond`、`OptionSpec`、`OptionResult`、`BondResult`、`Greeks`、`RateQuote`、`QuantError` 等（第 3 节）。
- MoonBit 的孤儿规则预计不允许给外来类型加方法（实现时先用小例子确认），所以 `today.add_months(6)` 这种方法写法行不通。
  草案一律用自由函数：`add_months(today, 6)`。见 Q4。

### 2.2 命名

- 函数和字段用 `snake_case`，类型用 `UpperCamel`。内核里 `BondFunctions::cleanPrice` 这类驼峰不外露。
- 必填参数用 `name~`（标签必填），可选参数用 `name? = 默认值`。位置参数最多一个，且是「主对象」（如期权规格、债券）。
- 构造「规格」的函数用名词（`european`、`fixed_bond`），计算函数用动词或方法名（`black_scholes`、`price_bond`、`implied_vol`）。
- 数值单位：利率、波动率、股息率一律小数（0.03 表示 3%）；时间单位是年；`theta` 是每年，另给 `theta_per_day`；`vega`、`rho` 是对 1.0（100%）变动的敏感度，不除以 100。

### 2.3 日期显式：`today~`

- 凡是依赖「今天」的函数都带 `today~ : Date`，**必填**（见 Q5）。
- 实现方式：函数体包在 `@observe.with_saved_settings(fn() { Settings::set(evaluation_date=Some(today)); ... })` 里，返回前自动还原。
  - 映射：`ql/observe::with_saved_settings`、`ql/observe::Settings::set(evaluation_date~)`。
  - 内核测试里就是这种写法（如 `ql/instruments/bonds/bonds_test.mbt:62-64`）。
- 用户不碰全局评估日。门面返回的 `Curve`、`Bond` 里记着自己的 `today`，对象之间 `today` 不一致时报 `InvalidInput`。

### 2.4 可选参数和默认值（统一表）

| 参数 | 类型 | 默认值 | 说明 |
| --- | --- | --- | --- |
| `calendar?` | `Calendar` | `target()` | 已定，见 Q3 |
| `day_counter?` | `DayCount` | 曲线 `Act365`，债券 `Thirty360(BondBasis)` | 已定，见 Q3 |
| `convention?` | `BusinessDayConvention` | `ModifiedFollowing` | 日期调整 |
| `frequency?` | `Frequency` | `Semiannual` | 债券付息 |
| `settlement_days?` | `Int` | 债券 2，曲线 2 | |
| `compounding?` | `Compounding` | `Continuous`（曲线）、`Compounded`（收益率） | |
| `div_yield?` | `Double` | `0.0` | 连续股息率 |
| `accuracy?` | `Double` | `1.0e-8` | 求解精度 |
| `max_iterations?` | `Int` | `100` | 求解次数 |

- 内核里有的默认值门面沿用：`FlatForward::new` 默认 `Continuous`、`Annual`（`ql/termstructures/yield/flatforward.mbt:17-23`）。

### 2.5 返回类型

- 结果是记录（`pub(all) struct`），派生 `Show`、`ToJson`、`Eq`。字段用 `Double`，缺失的量用 `Double?`。
- 对象（`Curve`、`Bond`、`OptionSpec`）是不透明结构，内部持有内核对象，不暴露 `Handle` 和观察者机制（内核里建 `Handle` 要写 `Handle::new(Observable::node)` 再 `link_to`，见 `ql/pricingengines/vanilla_american_approx/qdplusamericanengine_test.mbt:81-95`，用户不该看到）。
- v1 是**快照语义**：行情变了就重新建对象、重新调用函数。要「改行情后增量重算」的场景放 v2（见 Q8）。

### 2.6 错误类型

```moonbit
pub suberror QuantError {
  InvalidInput(field~ : String, reason~ : String) // 参数不合法
  NotConverged(what~ : String)                    // 求解、自举没收敛
  MissingFixing(index~ : String, date~ : Date)    // 缺历史定盘价
  NotAvailable(what~ : String)                    // 该方法不提供此结果，如二叉树没有 vega
  Internal(String)                                // 其余内核错误，保留原文
}
```

- 所有会失败的门面函数签名都是 `-> T raise QuantError`，不向用户暴露 `QlError` 和裸 `Error`。
- 映射规则（内核错误 → 门面错误）：
  - `@base.QlError::Requirement(msg)` → `InvalidInput`。内核只有消息文本，`field` 只能尽力从消息里取，取不到填 `"?"`。
  - 消息以 `Missing ` 开头且含 `fixing for` → `MissingFixing`（来源 `ql/indexes/interestrateindex.mbt:131`，靠文本匹配，脆弱）。
  - 消息以 `" not provided"` 结尾 → `NotAvailable`（来源 `ql/instruments/base/oneassetoption.mbt:189-192`）。
  - 求解器不收敛：内核抛的是裸 `Error`（如 `Brent::solve_with_bracket ... raise`），门面在自己的求解循环里识别为 `NotConverged`。
  - 其余 `QlError::{Failure, Postcondition, Assertion}` 和任何别的 `Error` → `Internal(e.to_string())`。
- 映射集中在一个内部函数 `from_kernel_error(e : Error) -> QuantError`。内核缺结构化错误是第 6 节的缺口之一。

## 3. 类型草案

```moonbit
pub using @time { type Date, type Period, type Calendar, type DayCounter, type Frequency,
                  type BusinessDayConvention, enum TimeUnit }
pub using @valuation { enum OptionType }        // Call | Put（内核顺序是 Put 在前）
pub using @curvebase { enum Compounding }

pub enum DayCount { Act360; Act365; Thirty360; ActAct } // 映射 ql/time/daycounters，见 4.1
pub enum Market { Target; ChinaSse; ChinaIb; UnitedStates; UnitedKingdom; Japan; WeekendsOnly; Null }

pub struct Curve { priv inner : &@yield.YieldTermStructure; priv today : Date; ... }
pub struct Bond { priv inner : &@bonds.Bond; priv today : Date; priv settlement_days : Int; ... }
pub struct OptionSpec { kind : OptionType; strike : Double; expiry : Date; style : Style }
pub enum Style { European; American(earliest? : Date) }

pub(all) struct Greeks {
  delta : Double?; gamma : Double?; vega : Double?; theta : Double?
  theta_per_day : Double?; rho : Double?; dividend_rho : Double?
} derive(Show, ToJson, Eq)

pub(all) struct OptionResult { npv : Double; greeks : Greeks; method : String } derive(Show, ToJson, Eq)

pub(all) struct BondResult {
  npv : Double; clean_price : Double; dirty_price : Double; accrued : Double
  settlement_date : Date; yield_ : Double?; duration : Double?; convexity : Double?
} derive(Show, ToJson, Eq)

pub struct RateIndex { priv name : String; priv tenor : Period; ... } // 浮动利率指数，包内核 IborIndex

pub enum RateQuote {                       // 自举用的行情
  Deposit(tenor~ : Period, rate~ : Double)
  Fra(start_months~ : Int, end_months~ : Int, rate~ : Double)
  Swap(tenor~ : Period, rate~ : Double)
}
pub enum Interp { LogLinearDiscount; LinearZero; LinearForward; BackwardFlatForward }
```

- `DayCount`、`Market` 是门面枚举，函数 `to_day_counter`、`to_calendar` 转内核对象（见 Q6：也可以不要枚举，直接收内核 `DayCounter`）。
- `Curve` 方法：`discount(d)`、`zero_rate(d, compounding?)`、`forward_rate(d1, d2)`、`reference_date()`。

## 4. 函数清单和内核映射

### 4.1 日期和日历

| 门面函数 | 签名（草案） | 内核映射 |
| --- | --- | --- |
| `date` | `(year : Int, month : Int, day : Int) -> Date raise QuantError` | `ql/time::Date::new`（注意内核参数顺序是年、月、日） |
| `today_system` | `() -> Date raise QuantError` | `ql/time::Date::todays_date` |
| `parse_date` | `(s : String) -> Date raise QuantError`，接受 `YYYY-MM-DD` | **内核缺失**，门面自己拆串后调 `Date::new` |
| `add_days` / `add_months` / `add_years` | `(d : Date, n : Int) -> Date raise QuantError` | `ql/time::Date::add_days`；月、年用 `ql/time::Date::add_period(Period::new(n, Months/Years))` |
| `calendar_of` | `(Market) -> Calendar` | `ql/time::Calendar::new(implementation=Some(@calendars.X::new()))`，`X` 为 `TARGET`、`China`（`market=SSE/IB`）、`UnitedStates`、`UnitedKingdom`、`Japan`、`WeekendsOnly`；`Null` 用 `ql/time::NullCalendar::new` |
| `day_counter_of` | `(DayCount) -> DayCounter` | `ql/time/daycounters::{Actual360, Actual365Fixed, Thirty360, ActualActual}::new(..).to_day_counter()` |
| `is_business_day` | `(d, calendar? ) -> Bool` | `ql/time::Calendar::is_business_day` |
| `adjust` | `(d, calendar?, convention?) -> Date` | `ql/time::Calendar::adjust` |
| `advance_business_days` | `(d, n, calendar?, convention?) -> Date` | `ql/time::Calendar::advance(d, n, Days, convention~)` |
| `advance_period` | `(d, Period, calendar?, convention?, end_of_month? = false) -> Date` | `ql/time::Calendar::advance_period` |
| `business_days_between` | `(d1, d2, calendar?) -> Int` | `ql/time::Calendar::business_days_between` |
| `holidays` | `(d1, d2, calendar?) -> Array[Date]` | `ql/time::Calendar::holiday_list` |
| `year_fraction` | `(d1, d2, day_counter? ) -> Double` | `ql/time::DayCounter::year_fraction` |
| `schedule` | `(start~, end~, tenor~ : Period, calendar?, convention?, backward? = true) -> Array[Date]` | `ql/time/schedules::Schedule::new(.., Backward/Forward, false)` 后取 `Schedule::dates` |
| `imm_date` | `(code : String, ref_date? ) -> Date raise QuantError` | `ql/time/futures_codes::IMM::date(code, reference_date~)`；另有 `IMM::code`、`IMM::is_imm_date` |

### 4.2 曲线

| 门面函数 | 签名（草案） | 内核映射 |
| --- | --- | --- |
| `flat_curve` | `(rate~ : Double, today~ : Date, day_counter? = Act365, compounding? = Continuous, frequency? = Annual) -> Curve raise QuantError` | `ql/termstructures/yield::FlatForward::with_rate(today, rate, dc, compounding~, frequency~)` |
| `bootstrap_curve` | `(quotes : Array[RateQuote], today~ : Date, calendar? , day_counter? , convention?, settlement_days? = 2, interp? = LogLinearDiscount, fixed_frequency? = Annual, float_tenor? = 6M) -> Curve raise QuantError` | `ql/termstructures/yield/piecewise::PiecewiseYieldCurve::new_with_settlement_days(.., traits~, interpolator~)` |
| 　存款行情 | `Deposit` | `ql/termstructures/yield/helpers::DepositRateHelper::new(QuoteHandleInput::Value(r), tenor, fixing_days, cal, bdc, eom, dc)` |
| 　FRA 行情 | `Fra` | `ql/termstructures/yield/helpers::FraRateHelper::new_months(Value(r), m1, m2, fixing_days, cal, bdc, eom, dc)` |
| 　互换行情 | `Swap` | `ql/termstructures/yield/helpers::SwapRateHelper::with_index(Value(r), tenor, cal, fixed_freq, fixed_bdc, fixed_dc, ibor_index)`，`ibor_index` 来自 `ql/indexes::IborIndex::new(name, tenor, fixing_days, currency, cal, bdc, eom, dc)` |
| 　插值 | `Interp` | `LogLinearDiscount` → `traits=Discount` + `StandardBootstrapInterpolator::LogLinear`；`LinearZero` → `ZeroYield` + `Linear`；`LinearForward` → `ForwardRate` + `Linear`；`BackwardFlatForward` → `ForwardRate` + `BackwardFlat`（均在 `ql/termstructures/yield/piecewise`） |
| `Curve::discount` | `(Self, d : Date) -> Double` | `ql/termstructures/yield::YieldTermStructure::discount` |
| `Curve::zero_rate` | `(Self, d, compounding? = Continuous) -> Double` | `ql/termstructures/yield::YieldTermStructure::zero_rate_date(d, dc, comp)` 取 `InterestRate::rate` |
| `Curve::forward_rate` | `(Self, d1, d2, compounding? = Simple) -> Double` | `ql/termstructures/yield::YieldTermStructure::forward_rate_dates` |

- 自举内部要把 `Array[&BootstrapHelper]` 逐个上转型，用户不用管。
- 自举失败（不收敛、行情重复支点等）时，内核抛什么错没有逐项核对。门面统一归 `NotConverged`（求解失败）或 `InvalidInput`（行情本身不合法），实现时以内核测试为准。
- 预设：`euro_conventions()`（TARGET、Act360 存款、年付 30/360 互换、6M Euribor）作为 `bootstrap_curve` 的默认；其他预设见 Q7。

### 4.3 债券

| 门面函数 | 签名（草案） | 内核映射 |
| --- | --- | --- |
| `fixed_bond` | `(face? = 100.0, coupon~ : Double, issue~ : Date, maturity~ : Date, frequency? = Semiannual, day_counter? = Thirty360, calendar?, convention?, settlement_days? = 2, redemption? = 100.0) -> Bond raise QuantError` | 先用 `ql/time/schedules::Schedule::new(issue, maturity, Period::from_frequency(f), cal, bdc, bdc, Backward, false)`，再 `ql/instruments/bonds::FixedRateBond::new(settlement_days, face, schedule, [coupon], dc, payment_convention~, redemption~, issue_date~)` |
| `zero_bond` | `(face? = 100.0, maturity~ : Date, issue? , calendar?, convention?, settlement_days? = 2, redemption? = 100.0) -> Bond raise QuantError` | `ql/instruments/bonds::ZeroCouponBond::new(settlement_days, calendar, face, maturity, payment_convention~, redemption~, issue_date~)` |
| `floating_bond` | `(face? = 100.0, issue~, maturity~, index~ : RateIndex, spread? = 0.0, frequency? = Quarterly, day_counter?, calendar?, convention?, settlement_days? = 2) -> Bond raise QuantError` | `ql/instruments/bonds::FloatingRateBond::new(settlement_days, face, schedule, ibor_index, dc, spreads~, ..)`；之后必须 `ql/cashflows/coupons_swaps::setCouponPricer(bond.cashflows(), BlackIborCouponPricer::new())`（`bonds_test.mbt:915` 的做法） |
| `RateIndex` | `euribor(tenor)`、`shibor(tenor)`、`ibor_index(name, tenor, ...)` | `ql/indexes/ibor::Euribor::new(tenor, forwarding~)`、`ql/indexes/ibor::Shibor::new(tenor, forwarding~)`、`ql/indexes::IborIndex::new`；`forwarding` 由门面绑到传入的 `Curve` |
| `add_fixing` | `(index : RateIndex, d : Date, rate : Double) -> Unit` | `ql/curvebase::Index::add_fixing`（trait 方法，另有 `IndexManager::add_fixing(name, d, v)`） |
| `price_bond` | `(Bond, curve~ : Curve, today~ : Date) -> BondResult raise QuantError` | 见下 |
| `bond_yield` | `(Bond, clean_price~ : Double, today~, compounding? = Compounded, frequency? ) -> Double raise QuantError` | `ql/instruments/bonds::BondFunctions::yield_rate(bond, BondPrice::new(p, Clean), dc, comp, freq, accuracy~, max_iterations~)` |
| `bond_price_from_yield` | `(Bond, yield_~ : Double, today~, compounding?, frequency?) -> BondResult` | `ql/instruments/bonds::&Bond::clean_price_with_rate`、`dirty_price_with_rate` |

`price_bond` 的内部步骤和映射：

1. 评估日设为 `today`。
2. `DiscountingBondEngine::new(discount_curve=handle)`（`ql/instruments/bonds`），再 `ql/instruments/bonds::set_bond_pricing_engine(bond, engine)`。
3. `npv` ← `ql/valuation::Instrument::npv`；`clean_price`、`dirty_price` ← `ql/instruments/bonds::&Bond::clean_price`、`&Bond::dirty_price`；`accrued` ← `BondFunctions::accruedAmount`；`settlement_date` ← `Bond::settlement_date`。
4. `yield_` ← `BondFunctions::yield_rate` 对自己的 clean price 反算；`duration` ← `BondFunctions::duration(bond, InterestRate, duration_type~)`（修正久期）；`convexity` ← `BondFunctions::convexity`。
5. 浮动债的 `yield_`、`duration` 没有行业共识，v1 返回 `None`（Q9）。

### 4.4 期权定价和希腊值

| 门面函数 | 签名（草案） | 内核映射 |
| --- | --- | --- |
| `european` | `(kind : OptionType, strike~ : Double, expiry~ : Date) -> OptionSpec` | `ql/instruments/base::PlainVanillaPayoff::new(kind, strike)` + `ql/valuation::EuropeanExercise::new(expiry)` |
| `american` | `(kind, strike~, expiry~, earliest? : Date) -> OptionSpec` | 同上 + `ql/valuation::AmericanExercise::new(earliest, expiry)`；`earliest` 默认今天 |
| `black_scholes` | `(OptionSpec, spot~ : Double, vol~ : Double, curve~ : Curve, div_yield? = 0.0, today~ : Date) -> OptionResult raise QuantError` | 欧式解析，见下 |
| `american_approx` | `(OptionSpec, spot~, vol~, curve~, div_yield?, today~, method? = BaroneAdesiWhaley) -> OptionResult raise QuantError` | `ql/pricingengines/vanilla_american_approx::BaroneAdesiWhaleyApproximationEngine::new(process)` 或 `BjerksundStenslandApproximationEngine::new(process)` |
| `binomial` | `(OptionSpec, spot~, vol~, curve~, div_yield?, today~, steps? = 200, tree? = LeisenReimer) -> OptionResult raise QuantError` | `ql/pricingengines/vanilla_pde_lattice::BinomialVanillaEngine::new(process, steps, factory)`，`factory` 包 `ql/methods/lattices::{CoxRossRubinstein, JarrowRudd, LeisenReimer, Tian, Trigeorgis, Joshi4, AdditiveEQPBinomialTree}::new` |
| `black_price` | `(kind, strike~, forward~, std_dev~, discount? = 1.0) -> Double` | 无对象快速路径：`ql/pricingengines/formulas::black_formula(kind, strike, forward, std_dev, discount~)` |

- 组装（三个引擎共用）：
  1. 行情：`SimpleQuote::new(Some(spot))` → `ql/quotes::quote_handle`；曲线：`Curve` 内部的 `Handle`；股息曲线：`FlatForward::with_rate(today, div_yield, dc)`。
  2. 波动率：`ql/termstructures/volatility/equityfx::BlackConstantVol::new(today, calendar, vol, dc)`。
  3. 过程：`ql/processes/equity::GeneralizedBlackScholesProcess::new(spot_h, div_h, rf_h, vol_h)`（`BlackScholesMertonProcess::new` 参数顺序相同，都是 spot、股息、无风险、波动率；注意 `BlackScholesProcess::new` 没有股息参数）。
  4. 引擎：欧式用 `ql/pricingengines/vanilla_analytic::AnalyticEuropeanEngine::new(process)`。
  5. 期权：`ql/instruments/options::VanillaOption::new(payoff, exercise)` 后 `VanillaOption::set_pricing_engine(engine)`。
- 取值：
  - `npv` ← `ql/valuation::Instrument::npv`。
  - 希腊值 ← `ql/instruments/base::OneAssetOption::{delta, gamma, vega, theta, theta_per_day, rho, dividend_rho}`（通过 `VanillaOption.option` 字段访问）。
  - 内核这些访问器在引擎没给出时抛 `QlError::Requirement("xxx not provided")`，门面接住转成 `None`。
- 各方法能给出的希腊值（读各引擎源码得到，实现时以测试为准）：

| 方法 | delta | gamma | vega | theta | rho |
| --- | --- | --- | --- | --- | --- |
| `black_scholes` | 有 | 有 | 有 | 有 | 有 |
| `american_approx`（BAW） | 有 | 有 | 有 | 有 | 有 |
| `american_approx`（BjerksundStensland） | 有 | 有 | 有 | 有 | 有 |
| `binomial` | 有 | 有 | **无** | 有 | **无** |

- 快速路径：`ql/pricingengines/vanilla_analytic::analytic_european_engine(spot_quote, rf: FlatForward, div: FlatForward, vol)` 配 `ql/instruments/options::EuropeanOption`（第 0 阶段垂直切片用的）只返回价格，不带希腊值，门面不用，留给批量场景（Q10）。

### 4.5 隐含波动率

| 门面函数 | 签名（草案） | 内核映射 |
| --- | --- | --- |
| `implied_vol` | `(OptionSpec, price~ : Double, spot~, curve~, div_yield? = 0.0, today~, accuracy? = 1.0e-8, max_iterations? = 100, min_vol? = 1.0e-7, max_vol? = 4.0) -> Double raise QuantError` | 欧式走闭式反解；美式走求解循环，见下 |
| `implied_vol_black` | `(kind, strike~, forward~, price~, t~ : Double, discount? = 1.0) -> Double raise QuantError` | `ql/pricingengines/formulas::black_formula_implied_std_dev(kind, strike, forward, price, discount~, accuracy~, max_iterations~)`，再除以 `sqrt(t)` |
| `implied_vol_normal` | `(kind, strike~, forward~, price~, t~, discount? = 1.0)` | `ql/pricingengines/formulas::bachelier_black_formula_implied_vol(kind, strike, forward, t, price, discount~)`（Bachelier 正态波动率，可选） |

- 欧式：先算 `forward = spot * df_div(expiry) / df_rf(expiry)`、`discount = df_rf(expiry)`、`t = DayCounter::year_fraction(today, expiry)`，
  再调 `black_formula_implied_std_dev` 得到标准差，`vol = std_dev / sqrt(t)`。映射 `ql/pricingengines/formulas`。
- 美式（和任何用 `american_approx`、`binomial` 的场景）：门面自己写求解循环，用 `ql/math/solvers1d::Brent::solve_with_bracket` 在 `[min_vol, max_vol]` 上解 `price(vol) - target`，每步重建 `BlackConstantVol`。
- **内核缺失**：`VanillaOption` 上的隐含波动率方法，以及能直接喂给 `ql/pricingengines/implied_vol::ImpliedVolatilityHelper::calculate` 的 `EngineBinding`。
  `OneAssetOption::set_pricing_engine` 在函数内部造 `EngineBinding` 且不外露（`ql/instruments/base/oneassetoption.mbt:116`），所以这个 helper 对真实期权对象用不上。
- 解不出（价格低于内在价值、超出波动率上下界）报 `NotConverged` 或 `InvalidInput`，由门面在求解前先检查价格下限。

## 5. 端到端用法示例（草案，未编译）

示例 1：欧式期权，价格、希腊值、隐含波动率回算。

```moonbit
// 草案，未编译
fn example_option() -> Unit raise @quant.QuantError {
  let today = @quant.date(2026, 12, 4)
  let curve = @quant.flat_curve(rate=0.03, today~)
  let call = @quant.european(Call, strike=100.0, expiry=@quant.add_months(today, 6))
  let r = @quant.black_scholes(call, spot=100.0, vol=0.2, curve~, today~)
  println("npv=\{r.npv} delta=\{r.greeks.delta} vega=\{r.greeks.vega}")
  // 用价格反算波动率，应回到 0.2
  let iv = @quant.implied_vol(call, price=r.npv, spot=100.0, curve~, today~)
  println("iv=\{iv}")
}
```

示例 2：用存款、FRA、互换报价自举曲线，再给固定、零息、浮动三种债券定价。

```moonbit
// 草案，未编译
fn example_curve_and_bonds() -> Unit raise @quant.QuantError {
  let today = @quant.date(2026, 12, 4)
  let curve = @quant.bootstrap_curve([
    Deposit(tenor=@quant.months(3), rate=0.0310),
    Fra(start_months=3, end_months=6, rate=0.0325),
    Swap(tenor=@quant.years(2), rate=0.0340),
    Swap(tenor=@quant.years(5), rate=0.0362),
    Swap(tenor=@quant.years(10), rate=0.0385),
  ], today~)
  println("df(5y)=\{curve.discount(@quant.add_years(today, 5))}")

  let issue = @quant.date(2025, 6, 15)
  let fixed = @quant.fixed_bond(coupon=0.045, issue~, maturity=@quant.date(2035, 6, 15))
  let zero = @quant.zero_bond(maturity=@quant.date(2031, 6, 15))
  let float = @quant.floating_bond(issue~, maturity=@quant.date(2030, 6, 15),
    index=@quant.shibor(@quant.months(3)), spread=0.002)
  for b in [fixed, zero, float] {
    let r = @quant.price_bond(b, curve~, today~)
    println("clean=\{r.clean_price} dirty=\{r.dirty_price} yield=\{r.yield_}")
  }
  // 已知净价求到期收益率
  let ytm = @quant.bond_yield(fixed, clean_price=101.5, today~)
  println("ytm=\{ytm}")
}
```

示例 3：同一个美式看跌期权用三种方法定价，并做日期和日历运算。

```moonbit
// 草案，未编译
fn example_american_and_dates() -> Unit raise @quant.QuantError {
  let today = @quant.parse_date("2026-12-04")
  let cal = @quant.calendar_of(ChinaSse)
  let expiry = @quant.advance_period(today, @quant.months(6), calendar=cal)
  println("交易日数=\{@quant.business_days_between(today, expiry, calendar=cal)}")

  let curve = @quant.flat_curve(rate=0.025, today~)
  let put = @quant.american(Put, strike=100.0, expiry~)
  let baw = @quant.american_approx(put, spot=95.0, vol=0.3, curve~, div_yield=0.01, today~)
  let bin = @quant.binomial(put, spot=95.0, vol=0.3, curve~, div_yield=0.01, today~, steps=400)
  let bjs = @quant.american_approx(put, spot=95.0, vol=0.3, curve~, div_yield=0.01, today~,
    method=BjerksundStensland)
  println("baw=\{baw.npv} bjerksund_stensland=\{bjs.npv} tree=\{bin.npv}")
  match bin.greeks.vega {
    None => println("二叉树不给 vega，可用 american_approx 的 vega")
    Some(v) => println("vega=\{v}")
  }
  // 错误处理：捕获门面错误
  let _ = @quant.black_scholes(put, spot=-1.0, vol=0.3, curve~, today~) catch {
    InvalidInput(field~, reason~) => println("参数错误 \{field}: \{reason}")
    e => raise e
  }
}
```

## 6. 内核缺失接口清单

| # | 缺什么 | 影响 | 门面里的处理 | 参考位置 |
| --- | --- | --- | --- | --- |
| 1 | `VanillaOption` 上的隐含波动率方法，以及从期权对象取出 `EngineBinding` 的方法 | 美式、二叉树的隐含波动率没有现成入口 | 门面自己用 `Brent` 写求解循环 | `ql/instruments/base/oneassetoption.mbt:116` |
| 2 | 返回 `Double?` 的希腊值访问器（如 `OneAssetOption::greeks()`） | 每个希腊值缺失时抛错，要靠文本匹配转 `None` | 门面逐个 `catch` | `ql/instruments/base/oneassetoption.mbt:189-192` |
| 3 | 结构化错误：`QlError` 只有 `Requirement/Failure/Postcondition/Assertion` 加消息，没有 `NotConverged`、`MissingFixing`、字段名 | `QuantError` 的 `field`、`MissingFixing`、`NotAvailable` 只能靠消息文本匹配 | 文本匹配，集中在 `from_kernel_error` | `ql/base/pkg.generated.mbti:101-106`；`ql/indexes/interestrateindex.mbt:131` |
| 4 | 求解器、`Instrument::npv`、`Bond::clean_price` 的错误类型是裸 `raise`（不是 `raise QlError`） | 门面必须兜底 `Error` | 统一 `catch` 后分类 | `ql/math/solvers1d`、`ql/valuation::Instrument::npv`、`ql/instruments/bonds::&Bond::clean_price` |
| 5 | 日期解析（`YYYY-MM-DD`）、`Date`/`Period` 的 `ToJson` | `parse_date`、结果记录的 `to_json` | 门面自己实现 | `ql/time/pkg.generated.mbti` 只有 `iso_date` 这类格式化 holder |
| 6 | 给曲线、行情建 `Handle` 的一行写法（只有 `quotes::quote_handle`） | 门面内部要重复 `Handle::new(Observable::node)` + `link_to` | 门面写内部辅助函数 | `ql/pricingengines/vanilla_american_approx/qdplusamericanengine_test.mbt:81-95` |
| 7 | 日历、日计数的便捷构造（`target()`、`act365()` 之类） | 现在要 `Calendar::new(implementation=Some(X::new()))`、`.to_day_counter()` | 门面 `calendar_of`、`day_counter_of` | `ql/time/calendars`、`ql/time/daycounters` |
| 8 | 命名的二叉树引擎构造（如 `BinomialVanillaEngine::crr(process, steps)`） | 现在要自己写闭包并上转型 `&BinomialTree` | 门面包一层 | `ql/pricingengines/vanilla_pde_lattice/binomialengine.mbt:26-30` |
| 9 | 门面层需要的「读取已建期权的结果快照」：`VanillaOption` 没有一次返回价格加全部希腊值的方法 | 每个量都要单独调一次访问器（每次都会 `calculate`，有缓存，不重复计算） | 门面逐个取值后拼成 `Greeks` | `ql/instruments/base/pkg.generated.mbti:189-202` |

- 不算缺失、但要知道：内核 `Date::new` 的参数顺序是年、月、日；`OptionType` 在内核里 `Put` 排在 `Call` 前；
  内核里驼峰和蛇形命名混用（`BondFunctions::cleanPrice` 与 `&Bond::clean_price`），门面统一蛇形。

## 7. 已定事项（2026-12-12 cxw 确认按建议执行）

| # | 事项 | 结论 |
| --- | --- | --- |
| Q1 | 包名和是否拆子包 | 单包 `quant`，不拆子包。 |
| Q2 | 是否重导出内核类型 | 重导出 `Date`、`Period`、`Calendar`、`DayCounter`、`OptionType` 等用户必碰的类型，其余不导出。 |
| Q3 | 默认日历和计息约定 | 默认 `TARGET` 日历，曲线 `Act365`，债券 `30/360`，互换固定腿年付；中国预设放到后续阶段。 |
| Q4 | `add_months` 等日期运算写法 | 用自由函数 `add_months(d, n)`，不做 `Date` 包装类型。 |
| Q5 | `today~` 必填还是可选 | 必填。 |
| Q6 | 是否自带 `DayCount`、`Market` 枚举 | 自带，同时允许直接传内核 `DayCounter`、`Calendar`。 |
| Q7 | 约定预设 | v1 只给 `euro_conventions()`，中国预设（Shibor、FR007、LPR）放到后续阶段。 |
| Q8 | 快照语义还是可更新对象 | v1 用快照语义（按草案建议），可更新的行情对象留到 v2。 |
| Q9 | 浮动债券的 `yield_`、`duration` | v1 返回 `None`（按草案建议）。 |
| Q10 | 无对象的批量快速路径 | 只提供 `black_price`，其余不做。 |
| Q11 | 希腊值缺失时的表现 | 返回 `Double?`（`None`）。 |
| Q12 | 稳定性节奏 | v1 发布前冻结 `.mbti`，之后改动走 `docs/adr`；v0.x 期间允许破坏性变动，并在 `CHANGELOG.md` 记一行（按草案建议）。 |

## 8. 后续

- 本文已确认，作为门面 v1 的实现依据。
- 实现时：先按第 4 节建 `quant/` 包骨架和黑盒测试，再逐个实现；每个门面函数配一条与内核直接调用结果相等的对照测试，门面不引入新数值。
- 第 6 节的 #1、#2、#3 是请内核补，还是门面绕过，实现开工时再定。本文按「门面绕过」写。
