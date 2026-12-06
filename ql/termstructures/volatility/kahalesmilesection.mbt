// Ported from QuantLib v1.44 ql/termstructures/volatility/kahalesmilesection.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/kahalesmilesection.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Peter Caspers
// Copyright (C) 2013, 2015 Peter Caspers

///|
/// Black call-price function used by the Kahale construction.
pub struct KahaleCFunction {
  pub f_ : Double
  pub s_ : Double
  pub a_ : Double
  pub b_ : Double
  pub exponential_ : Bool
}

///|
pub fn KahaleCFunction::new(
  f : Double,
  s : Double,
  a : Double,
  b : Double,
) -> KahaleCFunction {
  { f_: f, s_: s, a_: a, b_: b, exponential_: false, }
}

///|
pub fn KahaleCFunction::exponential(a : Double, b : Double) -> KahaleCFunction {
  { f_: 0.0, s_: 0.0, a_: a, b_: b, exponential_: true, }
}

///|
pub fn KahaleCFunction::call(
  self : KahaleCFunction,
  k : Double,
) -> Double raise @base.QlError {
  if self.exponential_ {
    @core_math.exp(-self.a_ * k + self.b_)
  } else if self.s_ < @base.QL_EPSILON {
    (self.f_ - k).max(0.0) + self.a_ * k + self.b_
  } else {
    let d1 = @core_math.ln(self.f_ / k) / self.s_ + self.s_ / 2.0
    let d2 = d1 - self.s_
    let normal = @distributions.CumulativeNormalDistribution::new()
    self.f_ * normal.evaluate(d1) -
    k * normal.evaluate(d2) +
    self.a_ * k +
    self.b_
  }
}

///|
/// Parameters of the left-wing volatility solve.
pub struct KahaleSHelper {
  pub k0_ : Double
  pub c0_ : Double
  pub c0p_ : Double
  pub mut f_ : Double
}

///|
pub fn KahaleSHelper::new(
  k0 : Double,
  c0 : Double,
  c0p : Double,
) -> KahaleSHelper {
  { k0_: k0, c0_: c0, c0p_: c0p, f_: 0.0, }
}

///|
pub fn KahaleSHelper::call(
  self : KahaleSHelper,
  s_input : Double,
) -> Double raise @base.QlError {
  let s = s_input.max(0.0)
  let d20 = @distributions.InverseCumulativeNormal::standard_value(-self.c0p_)
  self.f_ = self.k0_ * @core_math.exp(s * d20 + s * s / 2.0)
  @base.ql_require(self.f_ < @base.QL_MAX_REAL, "dummy")
  KahaleCFunction::new(self.f_, s, 0.0, 0.0).call(self.k0_) - self.c0_
}

///|
impl @solvers1d.SolverFunction for KahaleSHelper with fn value(self, x) {
  self.call(x)
}

///|
impl @solvers1d.SolverFunction for KahaleSHelper with fn derivative(_self, _x) {
  None
}

///|
pub struct KahaleSHelper1 {
  pub k1_ : Double
  pub c0_ : Double
  pub c1_ : Double
  pub c1p_ : Double
  pub mut f_ : Double
  pub mut b_ : Double
}

///|
pub fn KahaleSHelper1::new(
  k1 : Double,
  c0 : Double,
  c1 : Double,
  c1p : Double,
) -> KahaleSHelper1 {
  { k1_: k1, c0_: c0, c1_: c1, c1p_: c1p, f_: 0.0, b_: 0.0, }
}

///|
pub fn KahaleSHelper1::call(
  self : KahaleSHelper1,
  s_input : Double,
) -> Double raise @base.QlError {
  let s = s_input.max(0.0)
  let d21 = @distributions.InverseCumulativeNormal::standard_value(-self.c1p_)
  self.f_ = self.k1_ * @core_math.exp(s * d21 + s * s / 2.0)
  @base.ql_require(self.f_ < @base.QL_MAX_REAL, "dummy")
  self.b_ = self.c0_ - self.f_
  KahaleCFunction::new(self.f_, s, 0.0, self.b_).call(self.k1_) - self.c1_
}

///|
impl @solvers1d.SolverFunction for KahaleSHelper1 with fn value(self, x) {
  self.call(x)
}

///|
impl @solvers1d.SolverFunction for KahaleSHelper1 with fn derivative(_self, _x) {
  None
}

///|
pub struct KahaleAHelper {
  pub k0_ : Double
  pub k1_ : Double
  pub c0_ : Double
  pub c1_ : Double
  pub c0p_ : Double
  pub c1p_ : Double
  pub mut s_ : Double
  pub mut f_ : Double
  pub mut b_ : Double
}

///|
pub fn KahaleAHelper::new(
  k0 : Double,
  k1 : Double,
  c0 : Double,
  c1 : Double,
  c0p : Double,
  c1p : Double,
) -> KahaleAHelper {
  {
    k0_: k0,
    k1_: k1,
    c0_: c0,
    c1_: c1,
    c0p_: c0p,
    c1p_: c1p,
    s_: 0.0,
    f_: 0.0,
    b_: 0.0,
  }
}

///|
pub fn KahaleAHelper::call(
  self : KahaleAHelper,
  a : Double,
) -> Double raise @base.QlError {
  let d20 = @distributions.InverseCumulativeNormal::standard_value(
    -self.c0p_ + a,
  )
  let d21 = @distributions.InverseCumulativeNormal::standard_value(
    -self.c1p_ + a,
  )
  let alpha = (d20 - d21) / (@core_math.ln(self.k0_) - @core_math.ln(self.k1_))
  let beta = d20 - alpha * @core_math.ln(self.k0_)
  self.s_ = -1.0 / alpha
  self.f_ = @core_math.exp(self.s_ * (beta + self.s_ / 2.0))
  @base.ql_require(self.f_ < @base.QL_MAX_REAL, "dummy")
  self.b_ = self.c0_ -
    KahaleCFunction::new(self.f_, self.s_, a, 0.0).call(self.k0_)
  KahaleCFunction::new(self.f_, self.s_, a, self.b_).call(self.k1_) - self.c1_
}

///|
impl @solvers1d.SolverFunction for KahaleAHelper with fn value(self, x) {
  self.call(x)
}

///|
impl @solvers1d.SolverFunction for KahaleAHelper with fn derivative(_self, _x) {
  None
}

///|
/// Arbitrage-free, C1 Kahale interpolation of a shifted-lognormal smile.
pub struct KahaleSmileSection {
  priv node_ : @observe.Node
  priv source_ : &SmileSection
  priv base_ : SmileSectionBase
  priv moneyness_grid_ : Array[Double]
  priv k_ : Array[Double]
  priv c_ : Array[Double]
  priv f_ : Double
  priv gap_ : Double
  priv mut left_index_ : Int32
  priv mut right_index_ : Int32
  priv mut c_functions_ : Array[KahaleCFunction?]
  priv interpolate_ : Bool
  priv exponential_extrapolation_ : Bool
  priv forced_left_index_ : Int32
  priv forced_right_index_ : Int32
  priv ssutils_ : SmileSectionUtils
}

///|
pub fn KahaleSmileSection::new(
  source : &SmileSection,
  atm? : Double,
  interpolate? : Bool,
  exponential_extrapolation? : Bool,
  delete_arbitrage_points? : Bool,
  moneyness_grid? : Array[Double],
  gap? : Double,
  forced_left_index? : Int32,
  forced_right_index? : Int32,
) -> KahaleSmileSection raise @base.QlError {
  @base.ql_require(
    source.volatility_type() == ShiftedLognormal,
    "KahaleSmileSection only supports shifted lognormal source sections",
  )
  let utils = SmileSectionUtils::new(
    source,
    moneyness_grid=moneyness_grid.unwrap_or([]),
    atm=atm.unwrap_or(@base.null()),
    delete_arbitrage_points=delete_arbitrage_points.unwrap_or(false),
  )
  let node = @observe.Node::new()
  node.register_with(@observe.Observable::node(source))
  let shift = source.shift()
  let strikes = utils.strike_grid().map(fn(x) { x + shift })
  let state : KahaleSmileSection = {
    node_: node,
    source_: source,
    base_: source.base(),
    moneyness_grid_: utils.money_grid(),
    k_: strikes,
    c_: utils.call_prices(),
    f_: utils.atm_level() + shift,
    gap_: gap.unwrap_or(1.0e-5),
    left_index_: 0,
    right_index_: 0,
    c_functions_: [],
    interpolate_: interpolate.unwrap_or(false),
    exponential_extrapolation_: exponential_extrapolation.unwrap_or(false),
    forced_left_index_: forced_left_index.unwrap_or(-1),
    forced_right_index_: forced_right_index.unwrap_or(2147483647),
    ssutils_: utils,
  }
  state.compute()
  state
}

///|
fn KahaleSmileSection::compute(
  self : KahaleSmileSection,
) -> Unit raise @base.QlError {
  let (left_index, right_index) = self.ssutils_.arbitragefree_indices()
  self.left_index_ = left_index
  self.right_index_ = right_index
  self.c_functions_ = Array::make(
    self.right_index_ - self.left_index_ + 2,
    None,
  )
  let solver = @solvers1d.Brent::new()
  let mut left_ok = false
  let mut secl = 0.0
  while !left_ok && self.left_index_ < self.right_index_ {
    try {
      let i = self.left_index_
      let k1 = self.k_[i]
      let c1 = self.c_[i]
      let c0 = self.c_[0]
      secl = (c1 - c0) / (k1 - self.k_[0])
      let sec = (self.c_[i + 1] - c1) / (self.k_[i + 1] - k1)
      let c1p = if self.interpolate_ {
        (secl + sec) / 2.0
      } else {
        -self.source_.digital_option_price(
          k1 - self.source_.shift() + self.gap_ / 2.0,
          option_type=Call,
          discount=1.0,
          gap=self.gap_,
        )
      }
      if !self.interpolate_ {
        @base.ql_require(secl < c1p && c1p <= 0.0, "dummy")
      }
      let helper = KahaleSHelper1::new(k1, c0, c1, c1p)
      let root = solver.solve_with_bracket(helper, 1.0e-12, 0.20, 0.0, 5.0) catch {
        _ => @base.ql_fail("Kahale left extrapolation solve failed")
      }
      ignore(helper.call(root))
      self.c_functions_[0] = Some(
        KahaleCFunction::new(helper.f_, root, 0.0, helper.b_),
      )
      let dig = SmileSection::digital_option_price(
        self,
        (k1 - self.source_.shift()) / 2.0,
        option_type=Call,
        discount=1.0,
        gap=self.gap_,
      )
      @base.ql_require(dig >= -c1p && dig <= 1.0, "dummy")
      left_ok = self.left_index_ >= self.forced_left_index_
      if !left_ok {
        self.left_index_ += 1
      }
    } catch {
      _ => self.left_index_ += 1
    }
  }
  @base.ql_require(
    self.left_index_ < self.right_index_,
    "can not extrapolate to left, right index of af region reached",
  )
  // Interpolation is solved independently on each core interval.
  if self.interpolate_ {
    let mut cp0 = 0.0
    let mut i = self.left_index_
    while i < self.right_index_ {
      let k0 = self.k_[i]
      let k1 = self.k_[i + 1]
      let c0 = self.c_[i]
      let c1 = self.c_[i + 1]
      let sec = (c1 - c0) / (k1 - k0)
      if i == self.left_index_ {
        cp0 = if i > 0 { (secl + sec) / 2.0 } else { sec }
      }
      let secr = if i == self.right_index_ - 1 {
        0.0
      } else {
        (self.c_[i + 2] - c1) / (self.k_[i + 2] - k1)
      }
      let cp1 = (sec + secr) / 2.0
      let helper = KahaleAHelper::new(k0, k1, c0, c1, cp0, cp1)
      try {
        let root = solver.solve_with_bracket(
          helper,
          1.0e-12,
          0.5 * (cp1 + 1.0 + cp0),
          cp1 + @base.QL_EPSILON,
          1.0 + cp0 - @base.QL_EPSILON,
        )
        ignore(helper.call(root))
        self.c_functions_[if self.left_index_ > 0 {
          i - self.left_index_ + 1
        } else {
          0
        }] = Some(KahaleCFunction::new(helper.f_, helper.s_, root, helper.b_))
        cp0 = cp1
        i += 1
      } catch {
        _ => {
          ignore(self.moneyness_grid_.remove(i + 1))
          ignore(self.k_.remove(i + 1))
          ignore(self.c_.remove(i + 1))
          ignore(self.c_functions_.remove(i + 1))
          self.right_index_ -= 1
        }
      }
    }
  }
  // Right wing uses the source digital or the local call slope.
  let mut right_ok = false
  while !right_ok && self.right_index_ > self.left_index_ {
    try {
      let i = self.right_index_
      let k0 = self.k_[i]
      let c0 = self.c_[i]
      let cp0 = if self.interpolate_ {
        0.5 * (c0 - self.c_[i - 1]) / (k0 - self.k_[i - 1])
      } else {
        -self.source_.digital_option_price(
          k0 - SmileSection::shift(self) - self.gap_ / 2.0,
          option_type=Call,
          discount=1.0,
          gap=self.gap_,
        )
      }
      if self.exponential_extrapolation_ {
        @base.ql_require(-cp0 / c0 > 0.0, "dummy")
        self.c_functions_[self.right_index_ - self.left_index_ + 1] = Some(
          KahaleCFunction::exponential(
            -cp0 / c0,
            @core_math.ln(c0) - cp0 / c0 * k0,
          ),
        )
      } else {
        let helper = KahaleSHelper::new(k0, c0, cp0)
        let root = solver.solve_with_bracket(helper, 1.0e-12, 0.20, 0.0, 5.0)
        ignore(helper.call(root))
        self.c_functions_[self.right_index_ - self.left_index_ + 1] = Some(
          KahaleCFunction::new(helper.f_, root, 0.0, 0.0),
        )
      }
      right_ok = self.right_index_ <= self.forced_right_index_
      if !right_ok {
        self.right_index_ -= 1
      }
    } catch {
      _ => self.right_index_ -= 1
    }
  }
  @base.ql_require(
    self.left_index_ < self.right_index_,
    "can not extrapolate to right, left index of af region reached",
  )
}

///|
fn KahaleSmileSection::index(
  self : KahaleSmileSection,
  strike : Double,
) -> Int32 {
  let mut lo = 0
  let mut hi = self.k_.length()
  while lo < hi {
    let mid = lo + (hi - lo) / 2
    if self.k_[mid] <= strike {
      lo = mid + 1
    } else {
      hi = mid
    }
  }
  (lo - self.left_index_).min(self.right_index_ - self.left_index_ + 1).max(0)
}

///|
pub fn KahaleSmileSection::left_core_strike(
  self : KahaleSmileSection,
) -> Double {
  self.k_[self.left_index_]
}

///|
pub fn KahaleSmileSection::right_core_strike(
  self : KahaleSmileSection,
) -> Double {
  self.k_[self.right_index_]
}

///|
pub fn KahaleSmileSection::core_indices(
  self : KahaleSmileSection,
) -> (Int32, Int32) {
  (self.left_index_, self.right_index_)
}

///|
pub fn KahaleSmileSection::atm_level(self : KahaleSmileSection) -> Double {
  self.f_
}

///|
pub fn KahaleSmileSection::base(self : KahaleSmileSection) -> SmileSectionBase {
  self.base_
}

///|
pub fn KahaleSmileSection::min_strike(self : KahaleSmileSection) -> Double {
  -SmileSection::shift(self)
}

///|
pub fn KahaleSmileSection::max_strike(_self : KahaleSmileSection) -> Double {
  @base.QL_MAX_REAL
}

///|
impl @observe.Observable for KahaleSmileSection with fn node(self) {
  self.node_
}

///|
pub impl SmileSection for KahaleSmileSection with fn base(self) {
  self.base_
}

///|
pub impl SmileSection for KahaleSmileSection with fn min_strike(self) {
  -SmileSection::shift(self)
}

///|
pub impl SmileSection for KahaleSmileSection with fn max_strike(_self) {
  @base.QL_MAX_REAL
}

///|
pub impl SmileSection for KahaleSmileSection with fn atm_level(self) raise @base.QlError {
  self.f_
}

///|
pub impl SmileSection for KahaleSmileSection with fn volatility_impl(
  self,
  strike,
) raise @base.QlError {
  let shifted = (strike + SmileSection::shift(self)).max(@base.QL_EPSILON)
  let i = self.index(shifted)
  if !self.interpolate_ &&
    i != 0 &&
    i != self.right_index_ - self.left_index_ + 1 {
    self.source_.volatility(strike)
  } else {
    let c = match self.c_functions_[i] {
      Some(f) => f.call(shifted)
      None => @base.ql_fail("missing Kahale call function")
    }
    let typ = if shifted >= self.f_ {
      @valuation.OptionType::Call
    } else {
      @valuation.OptionType::Put
    }
    let price = match typ {
      @valuation.OptionType::Put => strike - self.f_ + c
      @valuation.OptionType::Call => c
    }
    try
      @formulas.black_formula_implied_std_dev(typ, shifted, self.f_, price) /
      SmileSection::exercise_time(self).sqrt()
    catch {
      _ => 0.0
    }
  }
}

///|
pub impl SmileSection for KahaleSmileSection with fn exercise_date(self) {
  self.source_.exercise_date()
}

///|
pub impl SmileSection for KahaleSmileSection with fn exercise_time(self) raise @base.QlError {
  self.source_.exercise_time()
}

///|
pub impl SmileSection for KahaleSmileSection with fn reference_date(self) raise @base.QlError {
  self.source_.reference_date()
}

///|
pub impl SmileSection for KahaleSmileSection with fn day_counter(self) {
  self.source_.day_counter()
}

///|
pub impl SmileSection for KahaleSmileSection with fn volatility_type(self) {
  self.source_.volatility_type()
}

///|
pub impl SmileSection for KahaleSmileSection with fn shift(self) {
  self.source_.shift()
}

///|
pub impl SmileSection for KahaleSmileSection with fn option_price(
  self,
  strike,
  option_type?,
  discount?,
) raise @base.QlError {
  let shifted = (strike + SmileSection::shift(self)).max(@base.QL_EPSILON)
  let i = self.index(shifted)
  if self.interpolate_ ||
    i == 0 ||
    i == self.right_index_ - self.left_index_ + 1 {
    let call = match self.c_functions_[i] {
      Some(f) => f.call(shifted)
      None => @base.ql_fail("missing Kahale call function")
    }
    let is_call = match option_type.unwrap_or(Call) {
      Call => true
      Put => false
    }
    discount.unwrap_or(1.0) *
    (if is_call { call } else { call + shifted - self.f_ })
  } else {
    self.source_.option_price(
      strike,
      option_type=option_type.unwrap_or(Call),
      discount=discount.unwrap_or(1.0),
    )
  }
}

///|
pub impl SmileSection for KahaleSmileSection with fn update(self) {
  self.node_.touch()
}
