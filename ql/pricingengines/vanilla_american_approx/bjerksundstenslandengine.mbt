// Ported from QuantLib v1.44 ql/pricingengines/vanilla/bjerksundstenslandengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/bjerksundstenslandengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl
// Copyright (C) 2023 Klaus Spanderen

///|
/// Bjerksund and Stensland pricing engine for American options (1993).
pub struct BjerksundStenslandApproximationEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
/// A scalar with first derivatives in the model inputs and a second spot
/// derivative, used to evaluate the closed-form Greeks in the source engine.
priv struct BsJet {
  value : Double
  spot : Double
  spot2 : Double
  risk_free_discount : Double
  dividend_discount : Double
  variance : Double
}

///|
fn bs_jet_constant(value : Double) -> BsJet {
  {
    value,
    spot: 0.0,
    spot2: 0.0,
    risk_free_discount: 0.0,
    dividend_discount: 0.0,
    variance: 0.0,
  }
}

///|
fn bs_jet_add(a : BsJet, b : BsJet) -> BsJet {
  {
    value: a.value + b.value,
    spot: a.spot + b.spot,
    spot2: a.spot2 + b.spot2,
    risk_free_discount: a.risk_free_discount + b.risk_free_discount,
    dividend_discount: a.dividend_discount + b.dividend_discount,
    variance: a.variance + b.variance,
  }
}

///|
fn bs_jet_sub(a : BsJet, b : BsJet) -> BsJet {
  {
    value: a.value - b.value,
    spot: a.spot - b.spot,
    spot2: a.spot2 - b.spot2,
    risk_free_discount: a.risk_free_discount - b.risk_free_discount,
    dividend_discount: a.dividend_discount - b.dividend_discount,
    variance: a.variance - b.variance,
  }
}

///|
fn bs_jet_neg(a : BsJet) -> BsJet {
  {
    value: -a.value,
    spot: -a.spot,
    spot2: -a.spot2,
    risk_free_discount: -a.risk_free_discount,
    dividend_discount: -a.dividend_discount,
    variance: -a.variance,
  }
}

///|
fn bs_jet_mul(a : BsJet, b : BsJet) -> BsJet {
  {
    value: a.value * b.value,
    spot: a.spot * b.value + a.value * b.spot,
    spot2: a.spot2 * b.value + 2.0 * a.spot * b.spot + a.value * b.spot2,
    risk_free_discount: a.risk_free_discount * b.value +
    a.value * b.risk_free_discount,
    dividend_discount: a.dividend_discount * b.value +
    a.value * b.dividend_discount,
    variance: a.variance * b.value + a.value * b.variance,
  }
}

///|
fn bs_jet_reciprocal(a : BsJet) -> BsJet {
  let inverse = 1.0 / a.value
  let inverse_squared = inverse * inverse
  {
    value: inverse,
    spot: -a.spot * inverse_squared,
    spot2: 2.0 * a.spot * a.spot * inverse_squared * inverse -
    a.spot2 * inverse_squared,
    risk_free_discount: -a.risk_free_discount * inverse_squared,
    dividend_discount: -a.dividend_discount * inverse_squared,
    variance: -a.variance * inverse_squared,
  }
}

///|
fn bs_jet_exp(a : BsJet) -> BsJet {
  let result = @math.exp(a.value)
  {
    value: result,
    spot: result * a.spot,
    spot2: result * (a.spot2 + a.spot * a.spot),
    risk_free_discount: result * a.risk_free_discount,
    dividend_discount: result * a.dividend_discount,
    variance: result * a.variance,
  }
}

///|
fn bs_jet_ln(a : BsJet) -> BsJet {
  let inverse = 1.0 / a.value
  {
    value: @math.ln(a.value),
    spot: a.spot * inverse,
    spot2: a.spot2 * inverse - a.spot * a.spot * inverse * inverse,
    risk_free_discount: a.risk_free_discount * inverse,
    dividend_discount: a.dividend_discount * inverse,
    variance: a.variance * inverse,
  }
}

///|
fn bs_jet_sqrt(a : BsJet) -> BsJet {
  let root = a.value.sqrt()
  let first = 0.5 / root
  let spot = if root == 0.0 && a.spot == 0.0 { 0.0 } else { first * a.spot }
  let spot2 = if root == 0.0 && a.spot == 0.0 && a.spot2 == 0.0 {
    0.0
  } else {
    first * a.spot2 - 0.25 * a.spot * a.spot / (a.value * root)
  }
  {
    value: root,
    spot,
    spot2,
    risk_free_discount: first * a.risk_free_discount,
    dividend_discount: first * a.dividend_discount,
    variance: first * a.variance,
  }
}

///|
fn bs_jet_normal_cdf(a : BsJet) -> BsJet {
  let density = @math.exp(-0.5 * a.value * a.value) / 2.5066282746310005024
  {
    value: 0.5 * @ql_math.erfc(-a.value / 1.4142135623730950488),
    spot: density * a.spot,
    spot2: density * (a.spot2 - a.value * a.spot * a.spot),
    risk_free_discount: density * a.risk_free_discount,
    dividend_discount: density * a.dividend_discount,
    variance: density * a.variance,
  }
}

///|
impl Add for BsJet with fn add(self, other) {
  bs_jet_add(self, other)
}

///|
impl Sub for BsJet with fn sub(self, other) {
  bs_jet_sub(self, other)
}

///|
impl Neg for BsJet with fn neg(self) {
  bs_jet_neg(self)
}

///|
impl Mul for BsJet with fn mul(self, other) {
  bs_jet_mul(self, other)
}

///|
impl Div for BsJet with fn div(self, other) {
  bs_jet_mul(self, bs_jet_reciprocal(other))
}

///|
fn bs_jet_pow(base : BsJet, exponent : BsJet) -> BsJet {
  bs_jet_exp(exponent * bs_jet_ln(base))
}

///|
fn bs_jet_phi(
  s : BsJet,
  gamma : BsJet,
  h : BsJet,
  i : BsJet,
  r_t : BsJet,
  b_t : BsJet,
  variance : BsJet,
) -> BsJet {
  let root_variance = bs_jet_sqrt(variance)
  let lambda = -r_t +
    gamma * b_t +
    bs_jet_constant(0.5) * gamma * (gamma - bs_jet_constant(1.0)) * variance
  let d = -(bs_jet_ln(s / h) + (b_t + (gamma - bs_jet_constant(0.5)) * variance)) /
    root_variance
  let kappa = bs_jet_constant(2.0) * b_t / variance +
    (bs_jet_constant(2.0) * gamma - bs_jet_constant(1.0))
  let i_over_s = i / s
  let reflected_d = d -
    bs_jet_constant(2.0) * bs_jet_ln(i_over_s) / root_variance
  bs_jet_exp(lambda) *
  (
    bs_jet_normal_cdf(d) -
    bs_jet_pow(i_over_s, kappa) * bs_jet_normal_cdf(reflected_d)
  )
}

///|
priv struct BsCallApproximation {
  price : BsJet
  exercise_type : String
}

///|
fn bs_american_call(
  s : Double,
  x : Double,
  rf_d : Double,
  d_d : Double,
  variance : Double,
) -> BsCallApproximation {
  bs_american_call_with_times(s, x, rf_d, d_d, variance, 1.0, 1.0, 1.0)
}

///|
fn bs_american_call_with_times(
  s : Double,
  x : Double,
  rf_d : Double,
  d_d : Double,
  variance : Double,
  r_time : Double,
  q_time : Double,
  v_time : Double,
) -> BsCallApproximation {
  let spot = {
    value: s,
    spot: 1.0,
    spot2: 0.0,
    risk_free_discount: 0.0,
    dividend_discount: 0.0,
    variance: 0.0,
  }
  let strike = bs_jet_constant(x)
  let risk_free_discount = {
    value: rf_d,
    spot: 0.0,
    spot2: 0.0,
    risk_free_discount: 1.0,
    dividend_discount: 0.0,
    variance: 0.0,
  }
  let dividend_discount = {
    value: d_d,
    spot: 0.0,
    spot2: 0.0,
    risk_free_discount: 0.0,
    dividend_discount: 1.0,
    variance: 0.0,
  }
  let total_variance = {
    value: variance,
    spot: 0.0,
    spot2: 0.0,
    risk_free_discount: 0.0,
    dividend_discount: 0.0,
    variance: 1.0,
  }
  let b_t = bs_jet_ln(dividend_discount / risk_free_discount)
  let r_t = bs_jet_ln(bs_jet_constant(1.0) / risk_free_discount)
  let half = bs_jet_constant(0.5)
  let one = bs_jet_constant(1.0)
  let two = bs_jet_constant(2.0)
  let beta_radicand = (b_t / total_variance - half) *
    (b_t / total_variance - half) +
    two * r_t / total_variance
  let beta_radicand = if beta_radicand.value < 0.0 {
    bs_jet_constant(0.0)
  } else {
    beta_radicand
  }
  let beta = half - b_t / total_variance + bs_jet_sqrt(beta_radicand)
  let b_infinity = beta / (beta - one) * strike
  let b_zero = if b_t.value == r_t.value {
    strike
  } else {
    let candidate = r_t / (r_t - b_t) * strike
    if candidate.value > strike.value {
      candidate
    } else {
      strike
    }
  }
  let h_t = -(b_t + two * bs_jet_sqrt(total_variance)) *
    b_zero /
    (b_infinity - b_zero)
  let infinite_boundary = (beta.value - 1.0).abs() < 0.00000001
  let a = (b_t + two * bs_jet_sqrt(total_variance)) * b_zero
  let mut i = if infinite_boundary {
    b_zero + a
  } else {
    b_zero + (b_infinity - b_zero) * (one - bs_jet_exp(h_t))
  }
  if infinite_boundary {
    let sqrt_radicand = bs_jet_sqrt(beta_radicand).value
    let beta_b_over_v = b_t.value / variance - 0.5
    let variance_dv = 2.0 * (variance * v_time).sqrt()
    let beta_dq = if q_time == 0.0 {
      0.0
    } else {
      q_time * (1.0 / variance - beta_b_over_v / (sqrt_radicand * variance))
    }
    let beta_dr = if r_time == 0.0 {
      0.0
    } else {
      r_time *
      (
        -1.0 / variance +
        (beta_b_over_v / variance + 1.0 / variance) / sqrt_radicand
      )
    }
    let beta_dv = if variance_dv == 0.0 {
      0.0
    } else {
      b_t.value / (variance * variance) * variance_dv -
      (beta_b_over_v * b_t.value + r_t.value) *
      variance_dv /
      (sqrt_radicand * variance * variance)
    }
    let b_zero_dq = if d_d <= rf_d {
      0.0
    } else {
      x * @math.ln(rf_d) / (@math.ln(d_d) * @math.ln(d_d)) * q_time
    }
    let b_zero_dr = if d_d <= rf_d { 0.0 } else { -x * r_time / @math.ln(d_d) }
    let boundary_factor = b_t.value + 2.0 * variance.sqrt()
    let i_dq = b_zero_dq -
      q_time * b_zero.value +
      boundary_factor * b_zero_dq -
      a.value * a.value * beta_dq / (2.0 * x)
    let i_dr = b_zero_dr +
      r_time * b_zero.value +
      boundary_factor * b_zero_dr -
      a.value * a.value * beta_dr / (2.0 * x)
    let i_dv = variance_dv / variance.sqrt() * b_zero.value -
      a.value * a.value * beta_dv / (2.0 * x)
    i = {
      value: i.value,
      spot: i.spot,
      spot2: i.spot2,
      risk_free_discount: if r_time == 0.0 {
        i.risk_free_discount
      } else {
        i_dr / (-r_time * rf_d)
      },
      dividend_discount: if q_time == 0.0 {
        i.dividend_discount
      } else {
        i_dq / (-q_time * d_d)
      },
      variance: if variance_dv == 0.0 {
        i.variance
      } else {
        i_dv / variance_dv
      },
    }
  }
  let forward = spot * dividend_discount / risk_free_discount
  let q = bs_jet_ln(i / forward) / bs_jet_sqrt(total_variance)
  let mut price = bs_jet_constant(0.0)
  let mut exercise_type = "American"
  if s >= i.value {
    price = bs_jet_constant((s - x).max(0.0))
    exercise_type = "Immediate"
  } else if q.value > 12.5 {
    let d1 = (bs_jet_ln(forward / strike) + half * total_variance) /
      bs_jet_sqrt(total_variance)
    let d2 = d1 - bs_jet_sqrt(total_variance)
    price = risk_free_discount *
      (forward * bs_jet_normal_cdf(d1) - strike * bs_jet_normal_cdf(d2))
    exercise_type = "European"
  } else {
    price = (i - strike) *
      bs_jet_pow(spot / i, beta) *
      (one - bs_jet_phi(spot, beta, i, i, r_t, b_t, total_variance)) +
      spot * bs_jet_phi(spot, one, i, i, r_t, b_t, total_variance) -
      spot * bs_jet_phi(spot, one, strike, i, r_t, b_t, total_variance) -
      strike *
      bs_jet_phi(spot, bs_jet_constant(0.0), i, i, r_t, b_t, total_variance) +
      strike *
      bs_jet_phi(
        spot,
        bs_jet_constant(0.0),
        strike,
        i,
        r_t,
        b_t,
        total_variance,
      )
  }
  let european = bs_jet_european_call(
    spot, strike, risk_free_discount, dividend_discount, total_variance,
  )
  if price.value < european.value {
    { price: european, exercise_type: "European", }
  } else {
    { price, exercise_type, }
  }
}

///|
fn bs_jet_european_call(
  spot : BsJet,
  strike : BsJet,
  risk_free_discount : BsJet,
  dividend_discount : BsJet,
  variance : BsJet,
) -> BsJet {
  let forward = spot * dividend_discount / risk_free_discount
  let half = bs_jet_constant(0.5)
  let root_variance = bs_jet_sqrt(variance)
  let d1 = (bs_jet_ln(forward / strike) + half * variance) / root_variance
  let d2 = d1 - root_variance
  risk_free_discount *
  (forward * bs_jet_normal_cdf(d1) - strike * bs_jet_normal_cdf(d2))
}

///|
pub fn BjerksundStenslandApproximationEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> BjerksundStenslandApproximationEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
pub impl @observe.Observable for BjerksundStenslandApproximationEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for BjerksundStenslandApproximationEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for BjerksundStenslandApproximationEngine with fn calculate(
  self,
) raise {
  let arguments = self.engine.get_arguments()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("no exercise given")
  }
  @base.ql_require(
    exercise.type_() == @valuation.American,
    "not an American Option",
  )
  let american = match exercise.as_american_exercise() {
    Some(american) => american
    None => @base.ql_fail("non-American exercise given")
  }
  @base.ql_require(
    !@valuation.EarlyExercise::payoff_at_expiry(american),
    "payoff at expiry not handled",
  )
  let payoff = match arguments.payoff {
    Some(payoff) =>
      match @instruments.as_striked_type_payoff(payoff) {
        Some(payoff) => payoff
        None => @base.ql_fail("non-plain payoff given")
      }
    None => @base.ql_fail("no payoff given")
  }
  let expiry = @valuation.Exercise::last_date(american)
  let volatility = self.process.black_volatility().get()
  let dividends = self.process.dividend_yield().get()
  let risk_free = self.process.risk_free_rate().get()
  let variance = @equityfx.BlackVolTermStructure::black_variance(
    volatility,
    expiry,
    payoff.strike(),
  )
  let dividend_discount = @yield.YieldTermStructure::discount(dividends, expiry)
  let risk_free_discount = @yield.YieldTermStructure::discount(
    risk_free, expiry,
  )
  let spot = @quotes.Quote::value(self.process.state_variable().get())
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let strike = payoff.strike()
  @base.ql_require(
    @instruments.StrikedTypePayoff::payoff_kind(payoff) ==
    @instruments.PlainVanilla,
    "non-plain payoff given",
  )
  let option_type = @instruments.TypePayoff::option_type(payoff)
  let is_put = option_type == @valuation.Put
  let (spot, strike, risk_free_discount, dividend_discount) = if is_put {
    (strike, spot, dividend_discount, risk_free_discount)
  } else {
    (spot, strike, risk_free_discount, dividend_discount)
  }
  if dividend_discount > 1.0 && risk_free_discount > dividend_discount {
    @base.ql_fail("double-boundary case r<q<0 for a call given")
  }
  let results = self.engine.get_results()
  let mut exercise_type = if dividend_discount >= 1.0 &&
    dividend_discount >= risk_free_discount {
    "European"
  } else {
    "American"
  }
  let forward = spot * dividend_discount / risk_free_discount
  let black = @formulas.BlackCalculator::new(
    @valuation.Call,
    strike,
    forward,
    variance.sqrt(),
    discount=risk_free_discount,
  )
  let mut value = black.value()
  let mut delta = black.delta(spot)
  let mut gamma = black.gamma(spot)
  let mut rho = black.rho(
    @curvebase.TermStructure::day_counter(risk_free).year_fraction(
      @curvebase.TermStructure::reference_date(risk_free),
      expiry,
    ),
  )
  let mut dividend_rho = black.dividend_rho(
    @curvebase.TermStructure::day_counter(dividends).year_fraction(
      @curvebase.TermStructure::reference_date(dividends),
      expiry,
    ),
  )
  let mut vega = black.vega(
    @curvebase.TermStructure::day_counter(volatility).year_fraction(
      @curvebase.TermStructure::reference_date(volatility),
      expiry,
    ),
  )
  let mut theta = black.theta(
    spot,
    @curvebase.TermStructure::day_counter(volatility).year_fraction(
      @curvebase.TermStructure::reference_date(volatility),
      expiry,
    ),
  )
  let mut theta_per_day = black.theta_per_day(
    spot,
    @curvebase.TermStructure::day_counter(volatility).year_fraction(
      @curvebase.TermStructure::reference_date(volatility),
      expiry,
    ),
  )
  let mut strike_sensitivity = black.strike_sensitivity()
  let mut strike_gamma = gamma * (spot / strike) * (spot / strike)
  if exercise_type == "American" {
    let approximation = bs_american_call(
      spot, strike, risk_free_discount, dividend_discount, variance,
    )
    if approximation.exercise_type == "European" ||
      approximation.price.value < black.value() {
      exercise_type = "European"
    } else if approximation.exercise_type == "Immediate" {
      value = (spot - strike).max(0.0)
      exercise_type = "Immediate"
      delta = if spot >= strike { 1.0 } else { 0.0 }
      gamma = 0.0
      rho = 0.0
      dividend_rho = 0.0
      vega = 0.0
      theta = 0.0
      theta_per_day = 0.0
      strike_sensitivity = -delta
      strike_gamma = 0.0
    } else {
      let ref_date = @curvebase.TermStructure::reference_date(risk_free)
      let tomorrow = ref_date.add_days(1)
      let risk_free_day_counter = @curvebase.TermStructure::day_counter(
        risk_free,
      )
      let dividend_day_counter = @curvebase.TermStructure::day_counter(
        dividends,
      )
      let volatility_day_counter = @curvebase.TermStructure::day_counter(
        volatility,
      )
      let r_time = risk_free_day_counter.year_fraction(ref_date, expiry)
      let q_time = dividend_day_counter.year_fraction(ref_date, expiry)
      let v_time = volatility_day_counter.year_fraction(ref_date, expiry)
      let dtq = q_time - dividend_day_counter.year_fraction(tomorrow, expiry)
      let dtr = r_time - risk_free_day_counter.year_fraction(tomorrow, expiry)
      let dtv = v_time - volatility_day_counter.year_fraction(tomorrow, expiry)
      let approximation = bs_american_call_with_times(
        spot, strike, risk_free_discount, dividend_discount, variance, r_time, q_time,
        v_time,
      )
      let price = approximation.price
      value = price.value
      delta = price.spot
      gamma = price.spot2
      rho = -r_time * risk_free_discount * price.risk_free_discount
      dividend_rho = -q_time * dividend_discount * price.dividend_discount
      vega = price.variance * 2.0 * (variance * v_time).sqrt()
      let r_t = @math.ln(1.0 / risk_free_discount)
      let b_t = @math.ln(dividend_discount / risk_free_discount)
      let volatility_theta = if v_time == 0.0 {
        0.0
      } else {
        0.5 * vega * (variance / v_time).sqrt() / v_time * dtv
      }
      let risk_free_theta = if r_time == 0.0 {
        0.0
      } else {
        rho * r_t / (r_time * r_time) * dtr
      }
      let dividend_theta = if q_time == 0.0 {
        0.0
      } else {
        dividend_rho * (r_t - b_t) / (q_time * q_time) * dtq
      }
      theta_per_day = -(volatility_theta + risk_free_theta + dividend_theta)
      theta = 365.0 * theta_per_day
      strike_sensitivity = value / strike - spot / strike * delta
      strike_gamma = gamma * (spot / strike) * (spot / strike)
    }
  }
  if value < (spot - strike) * (1.0 + 10.0 * @base.QL_EPSILON) {
    value = (spot - strike).max(0.0)
    exercise_type = "Immediate"
    delta = if spot >= strike { 1.0 } else { 0.0 }
    gamma = 0.0
    rho = 0.0
    dividend_rho = 0.0
    vega = 0.0
    theta = 0.0
    theta_per_day = 0.0
    strike_sensitivity = -delta
    strike_gamma = 0.0
  }
  if is_put {
    let call_delta = delta
    let call_rho = rho
    let call_dividend_rho = dividend_rho
    let call_gamma = gamma
    delta = strike_sensitivity
    strike_sensitivity = call_delta
    gamma = strike_gamma
    strike_gamma = call_gamma
    rho = call_dividend_rho
    dividend_rho = call_rho
    let ref_date = @curvebase.TermStructure::reference_date(risk_free)
    let r_time = @curvebase.TermStructure::day_counter(risk_free).year_fraction(
      ref_date, expiry,
    )
    let q_time = @curvebase.TermStructure::day_counter(dividends).year_fraction(
      ref_date, expiry,
    )
    rho = rho * r_time / q_time
    dividend_rho = dividend_rho * q_time / r_time
  }
  results.instrument_results.set_values(value~)
  results.greeks.set_delta(Some(delta))
  results.greeks.set_gamma(Some(gamma))
  results.greeks.set_rho(Some(rho))
  results.greeks.set_dividend_rho(Some(dividend_rho))
  results.greeks.set_vega(Some(vega))
  results.greeks.set_theta(Some(theta))
  results.more_greeks.set_theta_per_day(Some(theta_per_day))
  results.more_greeks.set_strike_sensitivity(Some(strike_sensitivity))
  results.instrument_results.additional_results.set(
    "strikeGamma",
    @valuation.AdditionalResult::Real(strike_gamma),
  )
  results.instrument_results.additional_results.set(
    "exerciseType",
    @valuation.AdditionalResult::Text(exercise_type),
  )
}

///|
pub impl @instruments.OneAssetOptionEngine for BjerksundStenslandApproximationEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for BjerksundStenslandApproximationEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
