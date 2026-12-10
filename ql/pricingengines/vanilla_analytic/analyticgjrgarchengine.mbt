// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticgjrgarchengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticgjrgarchengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Yee Man Chan

///|
/// Analytic Edgeworth expansion engine for European GJR-GARCH options.
pub struct AnalyticGJRGARCHEngine {
  priv base : @framework.GenericModelEngine[
    @equity_model.GJRGARCHModel,
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv mut init : Bool
  priv mut h1_cache : Double
  priv mut b0_cache : Double
  priv mut b1_cache : Double
  priv mut b2_cache : Double
  priv mut b3_cache : Double
  priv mut lambda_cache : Double
  priv mut rate_cache : Double
  priv mut steps_cache : Int32
  priv mut m1_cache : Double
  priv mut m2_cache : Double
  priv mut m3_cache : Double
  priv mut v1_cache : Double
  priv mut v2_cache : Double
  priv mut z1_cache : Double
  priv mut x1_cache : Double
  priv mut mean_cache : Double
  priv mut variance_cache : Double
  priv mut skewness_cache : Double
  priv mut kurtosis_cache : Double
}

///|
pub fn AnalyticGJRGARCHEngine::new(
  model : @equity_model.GJRGARCHModel,
) -> Self raise @base.QlError {
  let base = @framework.GenericModelEngine::from_model(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
    model,
  )
  {
    base,
    init: false,
    h1_cache: 0.0,
    b0_cache: 0.0,
    b1_cache: 0.0,
    b2_cache: 0.0,
    b3_cache: 0.0,
    lambda_cache: 0.0,
    rate_cache: 0.0,
    steps_cache: 0,
    m1_cache: 0.0,
    m2_cache: 0.0,
    m3_cache: 0.0,
    v1_cache: 0.0,
    v2_cache: 0.0,
    z1_cache: 0.0,
    x1_cache: 0.0,
    mean_cache: 0.0,
    variance_cache: 0.0,
    skewness_cache: 0.0,
    kurtosis_cache: 0.0,
  }
}

///|
pub fn AnalyticGJRGARCHEngine::calculate(self : Self) -> Unit raise {
  let generic = @framework.GenericModelEngine::engine(self.base)
  let arguments = generic.get_arguments()
  let results = generic.get_results()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not an European option",
  )
  let payoff = match arguments.payoff {
    Some(payoff) => @instruments.as_striked_type_payoff(payoff)
    None => None
  }
  let payoff = match payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("non-striked payoff given")
  }
  let process = self.base.model().get().process()
  let expiry = exercise.last_date()
  let risk_free_curve = process.riskFreeRate().get()
  let dividend_curve = process.dividendYield().get()
  let risk_free_discount = risk_free_curve.discount(expiry)
  let dividend_discount = dividend_curve.discount(expiry)
  let spot = process.s0().get().value()
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let strike = payoff.strike()
  let term = @processes.StochasticProcess::time(process, expiry)
  let steps = @math.floor(process.daysPerYear() * term + 0.5).to_int()
  let rate = -@math.ln(risk_free_discount / dividend_discount) /
    (process.daysPerYear() * term)
  let h1 = process.v0()
  let b0 = process.omega()
  let b2 = process.alpha()
  let b1 = process.beta()
  let b3 = process.gamma()
  let lambda = process.lambda()
  let normal = @distributions.CumulativeNormalDistribution::new()
  let n_lambda = normal.evaluate(lambda)
  let density_lambda = @math.exp(-lambda * lambda / 2.0) /
    (@base.M_SQRTPI * @base.M_SQRT2)

  let constants_match = self.init &&
    b1 == self.b1_cache &&
    b2 == self.b2_cache &&
    b3 == self.b3_cache &&
    lambda == self.lambda_cache
  let (m1, m2, m3, v1, v2, z1, x1) = if constants_match {
    (
      self.m1_cache,
      self.m2_cache,
      self.m3_cache,
      self.v1_cache,
      self.v2_cache,
      self.z1_cache,
      self.x1_cache,
    )
  } else {
    let lambda2 = lambda * lambda
    let lambda3 = lambda2 * lambda
    let lambda4 = lambda2 * lambda2
    let lambda5 = lambda4 * lambda
    let lambda6 = lambda3 * lambda3
    let m1 = b1 +
      (b2 + b3 * n_lambda) * (1.0 + lambda2) +
      b3 * lambda * density_lambda
    let m2 = b1 * b1 +
      b2 * b2 * (lambda4 + 6.0 * lambda2 + 3.0) +
      (b3 * b3 + 2.0 * b2 * b3) *
      (
        lambda4 * n_lambda +
        lambda3 * density_lambda +
        6.0 * lambda2 * n_lambda +
        5.0 * lambda * density_lambda +
        3.0 * n_lambda
      ) +
      2.0 * b1 * b2 * (1.0 + lambda2) +
      2.0 * b3 * b1 * (lambda2 * n_lambda + lambda * density_lambda + n_lambda)
    let m3 = b1 * b1 * b1 +
      (3.0 * b3 * b3 * b1 + 6.0 * b1 * b2 * b3) *
      (
        lambda3 * density_lambda +
        5.0 * lambda * density_lambda +
        3.0 * n_lambda +
        lambda4 * n_lambda +
        6.0 * lambda2 * n_lambda
      ) +
      b2 * b2 * b2 * (15.0 + lambda6 + 15.0 * lambda4 + 45.0 * lambda2) +
      (b3 * b3 * b3 + 3.0 * b2 * b2 * b3 + 3.0 * b3 * b3 * b2) *
      (
        lambda5 * density_lambda +
        14.0 * lambda3 * density_lambda +
        33.0 * lambda * density_lambda +
        15.0 * n_lambda +
        15.0 * lambda4 * n_lambda +
        45.0 * lambda2 * n_lambda +
        lambda6 * n_lambda
      ) +
      3.0 * b1 * b1 * b2 * (1.0 + lambda2) +
      3.0 *
      b1 *
      b1 *
      b3 *
      (lambda * density_lambda + n_lambda + lambda2 * n_lambda) +
      3.0 * b1 * b2 * b2 * (3.0 + lambda4 + 6.0 * lambda2)
    let v1 = -2.0 * b2 * lambda -
      2.0 * b3 * (density_lambda + lambda * n_lambda)
    let v2 = -4.0 * b2 * b2 * (3.0 * lambda + lambda3) -
      (4.0 * b3 * b3 + 8.0 * b2 * b3) *
      (
        lambda2 * density_lambda +
        2.0 * density_lambda +
        lambda3 * n_lambda +
        3.0 * lambda * n_lambda
      ) -
      4.0 * b1 * b2 * lambda -
      4.0 * b3 * b1 * (density_lambda + lambda * n_lambda)
    let z1 = b1 +
      b2 * (3.0 + lambda2) +
      b3 * (lambda * density_lambda + 3.0 * n_lambda + lambda2 * n_lambda)
    let x1 = -6.0 * b2 * lambda -
      2.0 * b3 * (4.0 * density_lambda + 3.0 * lambda * n_lambda)
    self.b1_cache = b1
    self.b2_cache = b2
    self.b3_cache = b3
    self.lambda_cache = lambda
    self.m1_cache = m1
    self.m2_cache = m2
    self.m3_cache = m3
    self.v1_cache = v1
    self.v2_cache = v2
    self.z1_cache = z1
    self.x1_cache = x1
    (m1, m2, m3, v1, v2, z1, x1)
  }

  let moments_match = self.init &&
    constants_match &&
    b0 == self.b0_cache &&
    h1 == self.h1_cache &&
    steps == self.steps_cache
  let mut effective_rate = rate
  let (mean, variance, skewness, kurtosis) = if moments_match {
    effective_rate = self.rate_cache
    (
      self.mean_cache,
      self.variance_cache,
      self.skewness_cache,
      self.kurtosis_cache,
    )
  } else {
    let (mean, variance, skewness, kurtosis) = compute_gjr_moments(
      steps, b0, h1, rate, m1, m2, m3, v1, v2, z1, x1,
    )
    self.mean_cache = mean
    self.variance_cache = variance
    self.skewness_cache = skewness
    self.kurtosis_cache = kurtosis
    self.rate_cache = rate
    self.steps_cache = steps
    self.b0_cache = b0
    self.h1_cache = h1
    (mean, variance, skewness, kurtosis)
  }

  let stdev = variance.sqrt()
  let delta = (mean - effective_rate * steps.to_double() + variance / 2.0) /
    stdev
  let d = (
      @math.ln(spot / strike) +
      (effective_rate * steps.to_double() + variance / 2.0)
    ) /
    stdev
  let d1 = d + delta
  let normal_d1 = normal.evaluate(d1)
  let c = spot * @math.exp(delta * stdev) * normal_d1 -
    strike *
    @math.exp(-effective_rate * steps.to_double()) *
    normal.evaluate(d1 - stdev)
  let density_d1 = @math.exp(-d1 * d1 / 2.0) / (@base.M_SQRTPI * @base.M_SQRT2)
  let a3 = spot *
    @math.exp(delta * stdev) *
    stdev *
    ((2.0 * stdev - d1) * density_d1 + variance * normal_d1) /
    6.0
  let a4 = spot *
    @math.exp(delta * stdev) *
    stdev *
    (
      (d1 * d1 - 1.0 - 3.0 * stdev * (d1 - stdev)) * density_d1 -
      variance * stdev * normal_d1
    ) /
    24.0
  let call_value = c + skewness * a3 + (kurtosis - 3.0) * a4
  let option_value = match @instruments.TypePayoff::option_type(payoff) {
    @valuation.Call => call_value
    @valuation.Put =>
      call_value + strike * risk_free_discount / dividend_discount - spot
  }
  results.instrument_results.set_values(value=option_value)
  self.init = true
}

///|
fn compute_gjr_moments(
  steps : Int32,
  b0 : Double,
  h1 : Double,
  rate : Double,
  m1 : Double,
  m2 : Double,
  m3 : Double,
  v1 : Double,
  v2 : Double,
  z1 : Double,
  x1 : Double,
) -> (Double, Double, Double, Double) {
  let mut s_eh = 0.0
  let mut s_eh2 = 0.0
  let mut s_ehh = 0.0
  let mut s_eh1_2eh = 0.0
  let mut s_ehhh = 0.0
  let mut s_eh2h = 0.0
  let mut s_ehh2 = 0.0
  let mut s_eh3 = 0.0
  let mut s_eh1_2eh2 = 0.0
  let mut s_eh3_2eh = 0.0
  let mut s_eh1_2ehh = 0.0
  let mut s_ehh1_2eh = 0.0
  let mut s_ehe2h = 0.0
  let mut s_eh1_2eh1_2eh = 0.0
  let mut s_eh3_2e3h = 0.0
  let mut i = 0
  let mut m1i = 1.0
  let mut m2i = 1.0
  let mut m3i = 1.0
  while i < steps {
    let m1iminusm2i = m1i - m2i
    let m1iminusm3i = m1i - m3i
    let m2iminusm3i = m2i - m3i
    let eh = b0 * (1.0 - m1i) / (1.0 - m1) + m1i * h1
    let eh2 = b0 *
      b0 *
      (
        (1.0 + m1) * (1.0 - m2i) / (1.0 - m2) -
        2.0 * m1 * m1iminusm2i / (m1 - m2)
      ) /
      (1.0 - m1) +
      2.0 * b0 * m1 * m1iminusm2i * h1 / (m1 - m2) +
      m2i * h1 * h1
    let eh3 = b0 *
      b0 *
      b0 *
      (
        (1.0 - m3i) / (1.0 - m3) +
        3.0 *
        m2 *
        ((1.0 - m3i) / (1.0 - m3) - m2iminusm3i / (m2 - m3)) /
        (1.0 - m2) +
        3.0 *
        m1 *
        ((1.0 - m3i) / (1.0 - m3) - m1iminusm3i / (m1 - m3)) /
        (1.0 - m1) +
        6.0 *
        m1 *
        m2 *
        (
          ((1.0 - m3i) / (1.0 - m3) - m2iminusm3i / (m2 - m3)) / (1.0 - m2) +
          (m2iminusm3i / (m2 - m3) - m1iminusm3i / (m1 - m3)) / (m1 - m2)
        ) /
        (1.0 - m1)
      ) +
      3.0 *
      b0 *
      b0 *
      m1 *
      h1 *
      (
        m1iminusm3i / (m1 - m3) +
        2.0 *
        m2 *
        (m1iminusm3i / (m1 - m3) - m2iminusm3i / (m2 - m3)) /
        (m1 - m2)
      ) +
      3.0 * b0 * m2 * h1 * h1 * m2iminusm3i / (m2 - m3) +
      m3i * h1 * h1 * h1
    let eh3_2 = 0.375 * @math.pow(eh, -0.5) * eh2 + 0.625 * @math.pow(eh, 1.5)
    let eh5_2 = 1.875 * @math.pow(eh, 0.5) * eh2 - 0.875 * @math.pow(eh, 2.5)
    s_eh = s_eh + eh
    s_eh2 = s_eh2 + eh2
    s_eh3 = s_eh3 + eh3
    let mut j = 0
    let mut m1j = 1.0
    let mut m1j1 = m1
    let mut m2j1 = m2
    while j < steps - i - 1 {
      let m1j1_minus_m2j1 = m1j1 - m2j1
      let ehh = b0 * eh * (1.0 - m1j1) / (1.0 - m1) + eh2 * m1j1
      let ehh2 = b0 *
        b0 *
        eh *
        (
          (1.0 + m1) * (1.0 - m2j1) / (1.0 - m2) -
          2.0 * m1 * m1j1_minus_m2j1 / (m1 - m2)
        ) /
        (1.0 - m1) +
        2.0 * b0 * m1 * eh2 * m1j1_minus_m2j1 / (m1 - m2) +
        m2j1 * eh3
      let eh2h = b0 * eh2 * (1.0 - m1j1) / (1.0 - m1) + m1j1 * eh3
      let eh1_2eh = v1 * m1j * eh3_2
      let eh1_2eh2 = 2.0 * b0 * v1 * m1j1_minus_m2j1 * eh3_2 / (m1 - m2) +
        v2 * m2j1 * eh5_2
      let m1ij1 = m1i * m1j1
      let ehij = b0 * (1.0 - m1ij1) / (1.0 - m1) + m1ij1 * h1
      let ehh3_2 = 0.375 * ehh2 / ehij.sqrt() +
        0.75 * ehij.sqrt() * ehh -
        0.125 * @math.pow(ehij, 1.5) * eh
      let eh3_2eh = v1 * m1j * eh5_2
      let eh3_2e3h = x1 * m1j * eh5_2
      let eh1_2eh3_2 = 0.375 * eh1_2eh2 / ehij.sqrt() +
        0.75 * ehij.sqrt() * eh1_2eh
      s_ehh = s_ehh + ehh
      s_eh1_2eh = s_eh1_2eh + eh1_2eh
      s_ehh2 = s_ehh2 + ehh2
      s_eh2h = s_eh2h + eh2h
      s_eh1_2eh2 = s_eh1_2eh2 + eh1_2eh2
      s_eh3_2eh = s_eh3_2eh + eh3_2eh
      s_ehe2h = s_ehe2h + b0 * eh * (1.0 - m1j1) / (1.0 - m1) + z1 * m1j * eh2
      s_eh3_2e3h = s_eh3_2e3h + eh3_2e3h
      let mut k = 0
      let mut m1k = 1.0
      let mut m1k1 = m1
      while k < steps - i - j - 2 {
        let ehhh = b0 * ehh * (1.0 - m1k1) / (1.0 - m1) + m1k1 * ehh2
        let eh1_2ehh = b0 * eh1_2eh * (1.0 - m1k1) / (1.0 - m1) +
          m1k1 * eh1_2eh2
        s_ehhh = s_ehhh + ehhh
        s_eh1_2ehh = s_eh1_2ehh + eh1_2ehh
        s_ehh1_2eh = s_ehh1_2eh + v1 * m1k * ehh3_2
        s_eh1_2eh1_2eh = s_eh1_2eh1_2eh + v1 * m1k * eh1_2eh3_2
        m1k = m1k * m1
        m1k1 = m1k1 * m1
        k = k + 1
      }
      m1j = m1j * m1
      m1j1 = m1j1 * m1
      m2j1 = m2j1 * m2
      j = j + 1
    }
    m1i = m1i * m1
    m2i = m2i * m2
    m3i = m3i * m3
    i = i + 1
  }
  let mean = steps.to_double() * rate - 0.5 * s_eh
  let sd1 = 2.0 * s_ehh + s_eh2
  let sd2 = s_eh
  let sd3 = s_eh1_2eh
  let ex2 = steps.to_double() * steps.to_double() * rate * rate -
    steps.to_double() * rate * s_eh +
    0.25 * sd1 +
    sd2 -
    sd3
  let st1 = 6.0 * s_ehhh + (3.0 * s_ehh2 + (3.0 * s_eh2h + s_eh3))
  let st2 = 3.0 * s_eh1_2eh
  let st3 = 2.0 * s_ehh1_2eh +
    (2.0 * s_eh1_2ehh + (2.0 * s_eh3_2eh + s_eh1_2eh2))
  let st4 = s_ehe2h + (s_ehh + (s_eh2 + 2.0 * s_eh1_2eh1_2eh))
  let ex3 = @math.pow(steps.to_double() * rate, 3.0) -
    1.5 * steps.to_double() * steps.to_double() * rate * rate * s_eh +
    3.0 * steps.to_double() * rate * (sd1 / 4.0 + sd2 - sd3) +
    (st2 - st1 / 8.0 + 3.0 * st3 / 4.0 - 3.0 * st4 / 2.0)
  let sq2 = 6.0 * s_ehe2h + (12.0 * s_eh1_2eh1_2eh + 3.0 * s_eh2)
  let sq4 = 2.0 * s_ehhh + 2.0 * s_ehh2
  let sq5 = 3.0 * s_ehh1_2eh +
    3.0 * s_eh1_2ehh +
    3.0 * s_eh3_2eh +
    3.0 * s_eh1_2eh2 +
    s_eh3_2e3h
  let ex4 = @math.pow(steps.to_double() * rate, 4.0) -
    2.0 * @math.pow(steps.to_double() * rate, 3.0) * s_eh +
    6.0 *
    steps.to_double() *
    steps.to_double() *
    rate *
    rate *
    (sd1 / 4.0 + sd2 - sd3) +
    steps.to_double() * rate * (4.0 * st2 - st1 / 2.0 + 3.0 * st3 - 6.0 * st4) +
    (sq2 + 3.0 * sq4 / 2.0 - 2.0 * sq5)
  let variance = ex2 - mean * mean
  let mut skewness = ex3 - 3.0 * variance * mean - mean * mean * mean
  let mut kurtosis = ex4 +
    6.0 * mean * mean * ex2 -
    3.0 * mean * mean * mean * mean -
    4.0 * mean * ex3
  skewness = skewness / @math.pow(variance, 1.5)
  kurtosis = kurtosis / @math.pow(variance, 2.0)
  (mean, variance, skewness, kurtosis)
}

///|
pub impl @observe.Observable for AnalyticGJRGARCHEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticGJRGARCHEngine with fn reset(
  self,
) {
  self.base.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticGJRGARCHEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @instruments.OneAssetOptionEngine for AnalyticGJRGARCHEngine with fn core(
  self,
) {
  @framework.GenericModelEngine::engine(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticGJRGARCHEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
