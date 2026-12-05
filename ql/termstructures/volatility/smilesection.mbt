// 移植自 QuantLib v1.44 的 smilesection.hpp 和 smilesection.cpp。该单元尚未登记入来源台账，暂用普通注释。
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mario Pucci
// Copyright (C) 2013, 2015 Peter Caspers
// Copyright (C) 2026 Yassine Idyiahia
//
// 定价与隐含波动率辅助函数移植自 QuantLib v1.44 的 blackformula.cpp。
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2003, 2004, 2005, 2006, 2007, 2008, 2012 Ferdinando Ametrano
// Copyright (C) 2006 Mark Joshi
// Copyright (C) 2006 StatPro Italia srl
// Copyright (C) 2007 Cristina Duminuco
// Copyright (C) 2007 Chiara Fornarola
// Copyright (C) 2013 Gary Kennedy
// Copyright (C) 2015, 2024 Peter Caspers
// Copyright (C) 2017 Klaus Spanderen
// Copyright (C) 2019 Wojciech Ślusarski
// Copyright (C) 2020 Marcin Rybacki

///|
/// Option side used in smile-section pricing.
pub(all) enum OptionType {
  Call
  Put
}

///|
/// State shared by concrete smile sections. Protected C++ state and helper
/// methods are exposed here so implementations in other packages can derive.
pub struct SmileSectionBase {
  priv node_ : @observe.Node
  priv floating : Bool
  priv mut observed_revision_ : UInt64
  priv mut reference_date_ : @time.Date?
  priv exercise_date_ : @time.Date?
  priv day_counter_ : @time.DayCounter
  priv mut exercise_time_ : Double
  priv volatility_type_ : VolatilityType
  priv shift_ : Double
}

///|
pub fn SmileSectionBase::new() -> SmileSectionBase {
  {
    node_: @observe.Node::new(),
    floating: false,
    observed_revision_: 0UL,
    reference_date_: None,
    exercise_date_: None,
    day_counter_: @time.DayCounter::new(),
    exercise_time_: 0.0,
    volatility_type_: ShiftedLognormal,
    shift_: 0.0,
  }
}

///|
pub fn SmileSectionBase::with_exercise_date(
  exercise_date : @time.Date,
  day_counter~ : @time.DayCounter = @time.DayCounter::new(),
  reference_date? : @time.Date,
  volatility_type~ : VolatilityType = ShiftedLognormal,
  shift~ : Double = 0.0,
) -> SmileSectionBase raise @base.QlError {
  let reference_date = match reference_date {
    Some(date) if !@base.is_null(date) => Some(date)
    _ => None
  }
  let floating = reference_date is None
  let state = {
    node_: @observe.Node::new(),
    floating,
    observed_revision_: 0UL,
    reference_date_: reference_date,
    exercise_date_: Some(exercise_date),
    day_counter_: day_counter,
    exercise_time_: 0.0,
    volatility_type_: volatility_type,
    shift_: shift,
  }
  state.initialize_exercise_time()
  if floating {
    state.node_.register_with(@observe.Settings::node())
    state.observed_revision_ = state.node_.verify()
  }
  state
}

///|
pub fn SmileSectionBase::with_exercise_time(
  exercise_time : Double,
  day_counter~ : @time.DayCounter = @time.DayCounter::new(),
  volatility_type~ : VolatilityType = ShiftedLognormal,
  shift~ : Double = 0.0,
) -> SmileSectionBase raise @base.QlError {
  @base.ql_require(
    exercise_time >= 0.0,
    "expiry time must be positive: \{exercise_time} not allowed",
  )
  {
    node_: @observe.Node::new(),
    floating: false,
    observed_revision_: 0UL,
    reference_date_: None,
    exercise_date_: None,
    day_counter_: day_counter,
    exercise_time_: exercise_time,
    volatility_type_: volatility_type,
    shift_: shift,
  }
}

///|
pub fn SmileSectionBase::node(self : SmileSectionBase) -> @observe.Node {
  self.node_
}

///|
/// Initializes exercise time from dates. This corresponds to a protected C++ method.
pub fn SmileSectionBase::initialize_exercise_time(
  self : SmileSectionBase,
) -> Unit raise @base.QlError {
  let reference_date = if self.floating {
    @observe.Settings::current().evaluation_date()
  } else {
    self.reference_date_
  }
  match (reference_date, self.exercise_date_) {
    (Some(reference_date), Some(exercise_date)) => {
      @base.ql_require(
        exercise_date >= reference_date,
        "expiry date must be greater than or equal to reference date",
      )
      let exercise_time = self.day_counter_.year_fraction(
        reference_date, exercise_date,
      )
      self.reference_date_ = Some(reference_date)
      self.exercise_time_ = exercise_time
    }
    _ => @base.ql_fail("exercise date and reference date are required")
  }
}

///|
/// Pulls floating-date changes after the registered observer revision advances.
pub fn SmileSectionBase::refresh(
  self : SmileSectionBase,
) -> Unit raise @base.QlError {
  if self.floating {
    let revision = self.node_.verify()
    if revision > self.observed_revision_ {
      let reference_date = match
        @observe.Settings::current().evaluation_date() {
        Some(date) => Some(date)
        None => @base.ql_fail("evaluation date not set")
      }
      self.reference_date_ = reference_date
      self.initialize_exercise_time()
      self.observed_revision_ = revision
    }
  }
}

///|
pub(open) trait SmileSection: @observe.Observable {
  fn base(Self) -> SmileSectionBase
  fn min_strike(Self) -> Double
  fn max_strike(Self) -> Double
  fn atm_level(Self) -> Double
  fn volatility_impl(Self, Double) -> Double raise @base.QlError
  fn variance_impl(Self, Double) -> Double raise @base.QlError = _
  fn variance(Self, Double) -> Double raise @base.QlError = _
  fn volatility(Self, Double) -> Double raise @base.QlError = _
  fn volatility_as(Self, Double, VolatilityType, shift? : Double) -> Double raise @base.QlError = _
  fn exercise_date(Self) -> @time.Date? = _
  fn exercise_time(Self) -> Double raise @base.QlError = _
  fn reference_date(Self) -> @time.Date raise @base.QlError = _
  fn day_counter(Self) -> @time.DayCounter = _
  fn volatility_type(Self) -> VolatilityType = _
  fn shift(Self) -> Double = _
  fn option_price(Self, Double, option_type? : OptionType, discount? : Double) -> Double raise @base.QlError = _
  fn digital_option_price(
    Self,
    Double,
    option_type? : OptionType,
    discount? : Double,
    gap? : Double,
  ) -> Double raise @base.QlError = _
  fn vega(Self, Double, discount? : Double) -> Double raise @base.QlError = _
  fn density(Self, Double, discount? : Double, gap? : Double) -> Double raise @base.QlError = _
  fn initialize_exercise_time(Self) -> Unit raise @base.QlError = _
  fn update(Self) -> Unit raise @base.QlError = _
}

///|
impl SmileSection with fn variance_impl(self, strike) raise @base.QlError {
  let volatility = self.volatility_impl(strike)
  volatility * volatility * self.exercise_time()
}

///|
impl SmileSection with fn variance(self, strike) raise @base.QlError {
  self.variance_impl(strike)
}

///|
impl SmileSection with fn volatility(self, strike) raise @base.QlError {
  self.volatility_impl(strike)
}

///|
impl SmileSection with fn volatility_as(self, strike, target_type, shift?) raise @base.QlError {
  let target_shift = shift.unwrap_or(0.0)
  if target_type == self.base().volatility_type_ &&
    @ql_math.close(target_shift, self.shift()) {
    self.volatility(strike)
  } else {
    let atm = self.atm_level()
    @base.ql_require(
      atm != @base.QL_MAX_REAL,
      "smile section must provide atm level to compute converted volatilties",
    )
    let option_type = if strike >= atm { Call } else { Put }
    let premium = self.option_price(strike, option_type~)
    let atm_premium = self.option_price(atm, option_type~)
    match target_type {
      ShiftedLognormal => {
        let stddev = black_implied_stddev(
          option_type, strike, atm, premium, target_shift,
        ) catch {
          _ =>
            chambers_implied_stddev(
              option_type, strike, atm, premium, atm_premium, target_shift,
            )
        }
        stddev / self.exercise_time().sqrt()
      }
      Normal =>
        normal_implied_volatility(strike, atm, self.exercise_time(), premium)
    }
  }
}

///|
impl SmileSection with fn exercise_date(self) {
  self.base().exercise_date_
}

///|
impl SmileSection with fn exercise_time(self) raise @base.QlError {
  let state = self.base()
  state.refresh()
  state.exercise_time_
}

///|
impl SmileSection with fn reference_date(self) raise @base.QlError {
  let state = self.base()
  state.refresh()
  let date = state.reference_date_
  @base.ql_require(
    date is Some(_),
    "referenceDate not available for this instance",
  )
  match date {
    Some(date) => date
    None => @base.ql_fail("referenceDate not available for this instance")
  }
}

///|
impl SmileSection with fn day_counter(self) {
  self.base().day_counter_
}

///|
impl SmileSection with fn volatility_type(self) {
  self.base().volatility_type_
}

///|
impl SmileSection with fn shift(self) {
  self.base().shift_
}

///|
impl SmileSection with fn initialize_exercise_time(self) raise @base.QlError {
  self.base().initialize_exercise_time()
}

///|
impl SmileSection with fn update(self) raise @base.QlError {
  self.base().refresh()
}

///|
impl SmileSection with fn option_price(self, strike, option_type?, discount?) raise @base.QlError {
  let atm = self.atm_level()
  @base.ql_require(
    !@base.is_null(atm),
    "smile section must provide atm level to compute option price",
  )
  let discount = discount.unwrap_or(1.0)
  let option_type = option_type.unwrap_or(Call)
  let volatility_type = self.volatility_type()
  let shift = if volatility_type == ShiftedLognormal {
    self.shift()
  } else {
    0.0
  }
  let stddev = if volatility_type == ShiftedLognormal &&
    (strike + shift).abs() < @base.QL_EPSILON {
    0.2
  } else {
    self.variance(strike).sqrt()
  }
  smile_option_value(
    volatility_type, strike, atm, shift, stddev, option_type, discount,
  )
}

///|
impl SmileSection with fn digital_option_price(
  self,
  strike,
  option_type?,
  discount?,
  gap?,
) raise @base.QlError {
  let lower_bound = if self.volatility_type() == ShiftedLognormal {
    -self.shift()
  } else {
    -@base.QL_MAX_REAL
  }
  let gap = gap.unwrap_or(1.0e-5)
  let discount = discount.unwrap_or(1.0)
  let option_type = option_type.unwrap_or(Call)
  let width = gap.max(strike.abs() * 1.0e-10)
  let left = (strike - width / 2.0).max(lower_bound)
  let right = left + width
  let side = match option_type {
    Call => 1.0
    Put => -1.0
  }
  side *
  (
    self.option_price(left, option_type~, discount~) -
    self.option_price(right, option_type~, discount~)
  ) /
  width
}

///|
impl SmileSection with fn density(self, strike, discount?, gap?) raise @base.QlError {
  let lower_bound = if self.volatility_type() == ShiftedLognormal {
    -self.shift()
  } else {
    -@base.QL_MAX_REAL
  }
  let gap = gap.unwrap_or(1.0e-4)
  let discount = discount.unwrap_or(1.0)
  let width = gap.max(strike.abs() * 1.0e-6)
  let left = (strike - width / 2.0).max(lower_bound)
  let right = left + width
  (
    self.digital_option_price(left, option_type=Call, discount~, gap=width) -
    self.digital_option_price(right, option_type=Call, discount~, gap=width)
  ) /
  width
}

///|
impl SmileSection with fn vega(self, strike, discount?) raise @base.QlError {
  let atm = self.atm_level()
  @base.ql_require(
    !@base.is_null(atm),
    "smile section must provide atm level to compute option vega",
  )
  let discount = discount.unwrap_or(1.0)
  if self.volatility_type() != ShiftedLognormal {
    return @base.ql_fail("vega for normal smilesection not yet implemented")
  }
  let stddev = self.variance(strike).sqrt()
  let time = self.exercise_time()
  let shift = self.shift()
  check_shifted_lognormal_inputs(strike, atm, shift)
  check_price_inputs(stddev, discount)
  let forward = atm + shift
  let shifted_strike = strike + shift
  if stddev == 0.0 || shifted_strike == 0.0 {
    return 0.0
  }
  let d1 = @core_math.ln(forward / shifted_strike) / stddev + 0.5 * stddev
  discount * forward * standard_normal_pdf(d1) * time.sqrt() * 0.01
}

///|
fn standard_normal_pdf(x : Double) -> Double {
  @base.M_1_SQRTPI / @base.M_SQRT2 * @core_math.exp(-0.5 * x * x)
}

///|
fn standard_normal_cdf(x : Double) -> Double {
  0.5 * @ql_math.erfc(-x / @base.M_SQRT2)
}

///|
fn check_shifted_lognormal_inputs(
  strike : Double,
  forward : Double,
  shift : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(shift >= 0.0, "displacement must be non-negative")
  @base.ql_require(
    strike + shift >= 0.0,
    "strike plus displacement must be non-negative",
  )
  @base.ql_require(
    forward + shift > 0.0,
    "forward plus displacement must be positive",
  )
}

///|
fn check_price_inputs(
  stddev : Double,
  discount : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(stddev >= 0.0, "standard deviation must be non-negative")
  @base.ql_require(discount > 0.0, "discount must be positive")
}

///|
priv struct BlackImpliedStddev {
  signed_strike : Double
  signed_forward : Double
  signed_moneyness : Double
  half_sign : Double
  premium : Double
}

///|
impl @solvers1d.SolverFunction for BlackImpliedStddev with fn value(
  self,
  stddev,
) {
  if stddev == 0.0 {
    return (self.signed_forward - self.signed_strike).max(0.0) - self.premium
  }
  let offset = self.half_sign * stddev
  let moneyness = self.signed_moneyness / stddev
  let value = self.signed_forward * standard_normal_cdf(moneyness + offset) -
    self.signed_strike * standard_normal_cdf(moneyness - offset)
  value.max(0.0) - self.premium
}

///|
impl @solvers1d.SolverFunction for BlackImpliedStddev with fn derivative(
  self,
  stddev,
) {
  let d1 = self.signed_moneyness / stddev + self.half_sign * stddev
  Some(self.signed_forward * standard_normal_pdf(d1))
}

///|
fn black_implied_stddev(
  option_type : OptionType,
  strike : Double,
  forward : Double,
  premium : Double,
  shift : Double,
) -> Double raise {
  check_shifted_lognormal_inputs(strike, forward, shift)
  @base.ql_require(premium >= 0.0, "option price must be non-negative")
  let sign = match option_type {
    Call => 1.0
    Put => -1.0
  }
  @base.ql_require(
    premium - sign * (forward - strike) >= 0.0,
    "option price implies a negative price under put-call parity",
  )
  let strike = strike + shift
  let forward = forward + shift
  // The QuantLib solver passes its shifted inputs and the displacement to
  // the approximation that supplies the initial guess.
  let guess_strike = strike + shift
  let guess_forward = forward + shift
  let sqrt_two_pi = (2.0 * @base.M_PI).sqrt()
  let guess = if guess_strike == guess_forward {
    premium * sqrt_two_pi / guess_forward
  } else {
    let delta = sign * (guess_forward - guess_strike)
    let value = premium - delta / 2.0
    let discriminant = value * value - delta * delta / @base.M_PI
    (value + discriminant.max(0.0).sqrt()) *
    sqrt_two_pi /
    (guess_forward + guess_strike)
  }
  @base.ql_ensure(
    guess >= 0.0,
    "initial standard deviation must be non-negative",
  )
  let function = {
    signed_strike: sign * strike,
    signed_forward: sign * forward,
    signed_moneyness: sign * @core_math.ln(forward / strike),
    half_sign: 0.5 * sign,
    premium,
  }
  let solver = @solvers1d.NewtonSafe::new()
  solver.set_max_evaluations(100)
  let stddev = solver.solve_with_bracket(function, 1.0e-6, guess, 0.0, 24.0)
  @base.ql_ensure(
    stddev >= 0.0,
    "implied standard deviation must be non-negative",
  )
  stddev
}

///|
fn chambers_implied_stddev(
  option_type : OptionType,
  strike : Double,
  forward : Double,
  premium : Double,
  atm_premium : Double,
  shift : Double,
) -> Double raise @base.QlError {
  check_shifted_lognormal_inputs(strike, forward, shift)
  @base.ql_require(premium >= 0.0, "option price must be non-negative")
  @base.ql_require(atm_premium >= 0.0, "ATM option price must be non-negative")
  let strike = strike + shift
  let forward = forward + shift
  let initial = @base.M_SQRT2 * @base.M_SQRTPI * atm_premium / forward
  let price = smile_option_value(
    ShiftedLognormal,
    strike,
    forward,
    0.0,
    initial,
    option_type,
    1.0,
  )
  let diff = premium - price
  let stddev = if @ql_math.close(diff, 0.0) || initial == 0.0 || strike == 0.0 {
    initial
  } else {
    let moneyness = @core_math.ln(forward / strike)
    let d1 = moneyness / initial + 0.5 * initial
    let d1_prime = -moneyness / (initial * initial) + 0.5
    let derivative = forward * standard_normal_pdf(d1)
    let second_derivative = forward * (-d1 * standard_normal_pdf(d1)) * d1_prime
    let discriminant = derivative * derivative + 2.0 * second_derivative * diff
    let adjustment = if second_derivative.abs() > 1.0e-10 && discriminant >= 0.0 {
      (-derivative + discriminant.sqrt()) / second_derivative
    } else if derivative.abs() > 1.0e-10 {
      diff / derivative
    } else {
      0.0
    }
    initial + adjustment
  }
  @base.ql_ensure(
    stddev >= 0.0,
    "implied standard deviation must be non-negative",
  )
  stddev
}

///|
fn normal_implied_volatility(
  strike : Double,
  forward : Double,
  time : Double,
  premium : Double,
) -> Double raise @base.QlError {
  if @ql_math.close_enough(strike, forward) {
    return premium / (time.sqrt() * standard_normal_pdf(0.0))
  }
  // The conversion selects the out-of-the-money option.
  if @ql_math.close_enough(premium, 0.0) {
    return 0.0
  }
  @base.ql_require(premium > 0.0, "option price implies negative time value")
  let phi_tilde = -(premium / (strike - forward)).abs()
  @base.ql_require(
    phi_tilde < 0.0,
    "inversePhiTilde requires a negative argument",
  )
  let estimate = if phi_tilde < -0.001882039271 {
    let g = 1.0 / (phi_tilde - 0.5)
    let g2 = g * g
    let numerator = 0.032114372355 -
      g2 * (0.016969777977 - g2 * (2.6207332461e-3 - 9.6066952861e-5 * g2))
    let denominator = 1.0 -
      g2 * (0.6635646938 - g2 * (0.14528712196 - 0.010472855461 * g2))
    g * (0.3989422804014326 + numerator / denominator * g2)
  } else {
    let h = (-@core_math.ln(-phi_tilde)).sqrt()
    (9.4883409779 - h * (9.6320903635 - h * (0.58556997323 + 2.1464093351 * h))) /
    (1.0 - h * (0.65174820867 + h * (1.5120247828 + 6.6437847132e-5 * h)))
  }
  let pdf = standard_normal_pdf(estimate)
  let q = (standard_normal_cdf(estimate) + pdf / estimate - phi_tilde) / pdf
  let x = estimate
  let refined = x +
    3.0 *
    q *
    x *
    x *
    (2.0 - q * x * (2.0 + x * x)) /
    (6.0 + q * x * (-12.0 + x * (6.0 * q + x * (-6.0 + q * x * (3.0 + x * x)))))
  ((strike - forward) / (refined * time.sqrt())).abs()
}

///|
fn smile_option_value(
  volatility_type : VolatilityType,
  strike : Double,
  atm : Double,
  shift : Double,
  stddev : Double,
  option_type : OptionType,
  discount : Double,
) -> Double raise @base.QlError {
  if volatility_type == ShiftedLognormal {
    check_shifted_lognormal_inputs(strike, atm, shift)
  }
  check_price_inputs(stddev, discount)
  let sign = match option_type {
    Call => 1.0
    Put => -1.0
  }
  let price = match volatility_type {
    ShiftedLognormal => {
      let forward = atm + shift
      let strike_shifted = strike + shift
      if stddev == 0.0 {
        discount * (sign * (atm - strike)).max(0.0)
      } else if strike_shifted == 0.0 {
        discount * (sign * forward).max(0.0)
      } else {
        let d1 = @core_math.ln(forward / strike_shifted) / stddev + 0.5 * stddev
        let d2 = d1 - stddev
        discount *
        sign *
        (
          forward * standard_normal_cdf(sign * d1) -
          strike_shifted * standard_normal_cdf(sign * d2)
        )
      }
    }
    Normal =>
      if stddev == 0.0 {
        discount * (sign * (atm - strike)).max(0.0)
      } else {
        let d = (atm - strike) / stddev
        discount *
        (
          stddev * standard_normal_pdf(d) +
          sign * (atm - strike) * standard_normal_cdf(sign * d)
        )
      }
  }
  @base.ql_ensure(price >= 0.0, "option price must be non-negative")
  price
}
