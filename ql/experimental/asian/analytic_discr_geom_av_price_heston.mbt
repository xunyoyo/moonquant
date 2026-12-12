// Ported from QuantLib v1.44 ql/experimental/asian/analytic_discr_geom_av_price_heston.hpp.
// Ported from QuantLib v1.44 ql/experimental/asian/analytic_discr_geom_av_price_heston.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Jack Gillett
// Copyright (C) 2020, 2021 Jack Gillett

///|
priv struct DiscreteAsianHestonDrift {
  start : Double
  expiry : Double
  fixings : FixedArray[Double]
}

///|
/// Prices European discrete geometric average-price Asian options under Heston
/// using the recursion of Kim, Kim, Kim and Wee (2016).
pub struct AnalyticDiscreteGeometricAveragePriceAsianHestonEngine {
  priv engine : @valuation.GenericEngine[
    @options.DiscreteAveragingAsianOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @heston.HestonProcess
  priv xi_right_limit : Double
  priv integrator : @integrals.GaussLegendreIntegration
  priv v0 : Double
  priv rho : Double
  priv kappa : Double
  priv theta : Double
  priv sigma : Double
  priv log_s0 : Double
  priv mut drift : DiscreteAsianHestonDrift?
}

///|
pub fn AnalyticDiscreteGeometricAveragePriceAsianHestonEngine::new(
  process : @heston.HestonProcess,
  xi_right_limit~ : Double = 100.0,
) -> Self raise @base.QlError {
  let integrator = @integrals.GaussLegendreIntegration::new(128)
  let engine = @valuation.GenericEngine::new(
    @options.DiscreteAveragingAsianOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  let log_s0 = @math.ln(process.s0().get().value())
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  {
    engine,
    process,
    xi_right_limit,
    integrator,
    v0: process.v0(),
    rho: process.rho(),
    kappa: process.kappa(),
    theta: process.theta(),
    sigma: process.sigma(),
    log_s0,
    drift: None,
  }
}

///|
/// Equation (11) and its time derivative for the backward recursion.
fn AnalyticDiscreteGeometricAveragePriceAsianHestonEngine::f_and_derivative(
  self : Self,
  z1 : @complex.Complex,
  z2 : @complex.Complex,
  tau : Double,
) -> (@complex.Complex, @complex.Complex) {
  let kappa_squared = self.kappa * self.kappa
  let temp = @complex.Complex::real_sub(
    kappa_squared,
    z1.mul_real(2.0).mul_real(self.sigma).mul_real(self.sigma),
  ).sqrt()
  let coefficient = @complex.Complex::real_sub(
    self.kappa,
    z2.mul_real(self.sigma).mul_real(self.sigma),
  )
  let argument = temp.mul_real(0.5 * tau)
  let sinh = argument.sinh()
  let cosh = argument.cosh()
  let f_tilde = temp.mul_real(0.5) * sinh + coefficient.mul_real(0.5) * cosh
  // QuantLib's limit branch tests only the model parameters.
  let f = if (kappa_squared - 2.0 * self.sigma * self.sigma).abs() < 1.0e-8 {
    coefficient.mul_real(0.5).add_real(1.0)
  } else {
    cosh + coefficient * sinh / temp
  }
  (f, f_tilde)
}

///|
/// Equation (14).
fn AnalyticDiscreteGeometricAveragePriceAsianHestonEngine::z(
  self : Self,
  s : @complex.Complex,
  w : @complex.Complex,
  k : Int32,
  n : Int32,
) -> @complex.Complex {
  let count = n.to_double()
  let weight = s.mul_real(count - k.to_double() + 1.0) + w.mul_real(count)
  let term1 = weight
    .mul_real(2.0 * self.rho * self.kappa - self.sigma)
    .div_real(2.0 * self.sigma * count)
  let term2 = (weight * weight)
    .mul_real(1.0 - self.rho * self.rho)
    .div_real(2.0 * count * count)
  term1 + term2
}

///|
/// Equation (15).
fn AnalyticDiscreteGeometricAveragePriceAsianHestonEngine::omega(
  self : Self,
  s : @complex.Complex,
  w : @complex.Complex,
  k : Int32,
  k_star : Int32,
  n : Int32,
) -> @complex.Complex {
  if k == k_star {
    @complex.Complex::new(0.0)
  } else if k == n + 1 {
    w.mul_real(self.rho).div_real(self.sigma)
  } else {
    s.mul_real(self.rho).div_real(self.sigma * n.to_double())
  }
}

///|
/// Equation (16), adjusted for time-dependent discount factors.
fn AnalyticDiscreteGeometricAveragePriceAsianHestonEngine::a(
  self : Self,
  s : @complex.Complex,
  w : @complex.Complex,
  t : Double,
  maturity : Double,
  k_star : Int32,
  fixing_times : ArrayView[Double],
  drift : DiscreteAsianHestonDrift,
) -> @complex.Complex {
  let n = fixing_times.length().to_double()
  let temp = -self.rho * self.kappa * self.theta / self.sigma
  let mut time_sum = 0.0
  let mut drift_sum = 0.0
  for i in k_star..<fixing_times.length() {
    time_sum += fixing_times[i]
    drift_sum += drift.fixings[i]
  }
  let term1 = (s.mul_real(n - k_star.to_double()).div_real(n) + w).mul_real(
    self.log_s0 - self.rho * self.v0 / self.sigma - t * temp - drift.start,
  )
  let term2 = (s.mul_real(time_sum).div_real(n) + w.mul_real(maturity)).mul_real(
      temp,
    ) +
    w.mul_real(drift.expiry) +
    s.mul_real(drift_sum).div_real(n)
  term1 + term2
}

///|
/// Equation (21). Uses the discount factors prepared by `calculate` for the
/// fixing schedule. `tau_k` is indexed from zero and must extend through n + 1.
pub fn AnalyticDiscreteGeometricAveragePriceAsianHestonEngine::phi(
  self : Self,
  s : @complex.Complex,
  w : @complex.Complex,
  t : Double,
  maturity : Double,
  k_star : Int32,
  fixing_times : ArrayView[Double],
  tau_k : ArrayView[Double],
) -> @complex.Complex raise @base.QlError {
  guard self.drift is Some(drift) else {
    @base.ql_fail("calculate must prepare the fixing schedule before phi")
  }
  let n = fixing_times.length()
  @base.ql_require(k_star >= 0 && k_star <= n, "invalid kStar")
  @base.ql_require(tau_k.length() >= n + 2, "incomplete tauK")
  @base.ql_require(
    k_star == n || drift.fixings.length() >= n,
    "incomplete fixing discounts",
  )
  let a_term = self.a(s, w, t, maturity, k_star, fixing_times, drift)
  let sigma_squared = self.sigma * self.sigma
  let zero = @complex.Complex::new(0.0)
  let log_factors = FixedArray::make(n - k_star + 1, zero)
  let mut omega_tilde = self.omega(s, w, n + 1, k_star, n)
  // Equation (19) depends only on the next fixing. Compute it backwards and
  // retain the factors for the forward summation in Equation (21).
  for i = n + 1; i > k_star; i = i - 1 {
    let dt = tau_k[i] - tau_k[i - 1]
    let (f, f_tilde) = self.f_and_derivative(
      self.z(s, w, i, n),
      omega_tilde,
      dt,
    )
    let ratio = f_tilde / f
    omega_tilde = self
      .omega(s, w, i - 1, k_star, n)
      .add_real(self.kappa / sigma_squared) -
      ratio.mul_real(2.0).div_real(sigma_squared)
    log_factors[i - k_star - 1] = f.log()
  }
  let omega_term = omega_tilde.mul_real(self.v0)
  let term3 = self.kappa *
    self.kappa *
    self.theta *
    (maturity - t) /
    sigma_squared
  let mut sum = zero
  for factor in log_factors {
    sum += factor
  }
  let term4 = sum
    .mul_real(2.0 * self.kappa * self.theta)
    .div_real(sigma_squared)
  ((a_term + omega_term).add_real(term3) - term4).exp()
}

///|
pub fn AnalyticDiscreteGeometricAveragePriceAsianHestonEngine::calculate(
  self : Self,
) -> Unit raise {
  let arguments = self.engine.get_arguments()
  guard arguments.exercise is Some(exercise) else {
    @base.ql_fail("no exercise given")
  }
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not an European Option",
  )
  // Arithmetic averaging uses this engine as a control variate.
  let (running_log, past_fixings) = if arguments.average_type
    is Some(@instruments.Geometric) {
    guard arguments.running_accumulator is Some(product) else {
      @base.ql_fail("null running product")
    }
    @base.ql_require(
      product > 0.0,
      "positive running product required: \{product} not allowed",
    )
    guard arguments.past_fixings is Some(past_fixings) else {
      @base.ql_fail("null past-fixing number")
    }
    @base.ql_require(past_fixings >= 0, "negative past-fixing number")
    (@math.ln(product), past_fixings)
  } else {
    (0.0, 0)
  }
  guard arguments.payoff is Some(payoff) &&
    @instruments.as_plain_vanilla_payoff(payoff) is Some(plain_payoff) else {
    @base.ql_fail("non-plain payoff given")
  }
  let strike = @instruments.StrikedTypePayoff::strike(plain_payoff)
  let expiry_time = @processes.StochasticProcess::time(
    self.process,
    exercise.last_date(),
  )
  @base.ql_require(expiry_time >= 0.0, "Expiry Date cannot be in the past")
  let risk_free = self.process.risk_free_rate().get()
  let expiry_dcf = @yield.YieldTermStructure::discount_time(
    risk_free, expiry_time,
  )
  let start_time = 0.0
  let future_times = []
  for date in arguments.fixing_dates {
    future_times.push(@processes.StochasticProcess::time(self.process, date))
  }
  future_times.sort()
  // Past fixings are dummy times, with the start time at index k_star in tau_k.
  let fixing_times = Array::make(past_fixings, -1.0)
  let tau_k = Array::make(past_fixings, -1.0)
  tau_k.push(start_time)
  for time in future_times {
    fixing_times.push(time)
    tau_k.push(time)
  }
  tau_k.push(expiry_time)
  let dividend = self.process.dividend_yield().get()
  let drift_at = fn(time) raise @base.QlError {
    let r = @yield.YieldTermStructure::discount_time(risk_free, time)
    let q = @yield.YieldTermStructure::discount_time(dividend, time)
    -@math.ln(r / q)
  }
  let start_drift = drift_at(start_time)
  let expiry_drift = drift_at(expiry_time)
  let fixing_drifts = FixedArray::make(fixing_times.length(), 1.0)
  for i, time in fixing_times {
    if time < 0.0 {
      continue
    }
    fixing_drifts[i] = drift_at(time)
  }
  self.drift = Some({
    start: start_drift,
    expiry: expiry_drift,
    fixings: fixing_drifts,
  })

  let prefactor = @math.exp(running_log / fixing_times.length().to_double())
  let adjusted_strike = strike / prefactor
  let phi = fn(s) raise @base.QlError {
    self.phi(
      s,
      @complex.Complex::new(0.0),
      start_time,
      expiry_time,
      past_fixings,
      fixing_times[:],
      tau_k[:],
    )
  }
  let term1 = 0.5 * (phi(@complex.Complex::new(1.0)).real() - adjusted_strike)
  let log_strike = @math.ln(adjusted_strike)
  // Equations (23) and (24), mapping the Gauss-Legendre nodes to the xi range.
  let term2 = @integrals.QuadratureRule::call(self.integrator, fn(xi) raise {
      let xi_dash = (0.5 + 1.0e-8 + 0.5 * xi) * self.xi_right_limit
      let i_xi = @complex.Complex::new(0.0, imag=xi_dash)
      let inner1 = phi(i_xi.add_real(1.0))
      let inner2 = phi(i_xi).mul_real(-adjusted_strike)
      let phase = @complex.Complex::new(0.0, imag=-xi_dash * log_strike).exp()
      0.5 * self.xi_right_limit * ((inner1 + inner2) * phase / i_xi).real()
    }) /
    3.141592653589793
  let value = match @instruments.TypePayoff::option_type(plain_payoff) {
    @valuation.Call => expiry_dcf * prefactor * (term1 + term2)
    @valuation.Put => expiry_dcf * prefactor * (-term1 + term2)
  }

  let spot = self.process.s0().get().value()
  let results = self.engine.get_results().instrument_results
  results.set_values(value~)
  let additional = results.additional_results
  additional.set("dcf", @valuation.Real(expiry_dcf))
  additional.set("s0", @valuation.Real(spot))
  additional.set("strike", @valuation.Real(strike))
  additional.set("expiryTime", @valuation.Real(expiry_time))
  additional.set("term1", @valuation.Real(term1))
  additional.set("term2", @valuation.Real(term2))
  additional.set("xiRightLimit", @valuation.Real(self.xi_right_limit))
  additional.set("fixingTimes", @valuation.Vector(fixing_times))
  additional.set("tauK", @valuation.Vector(tau_k))
  additional.set("adjustedStrike", @valuation.Real(adjusted_strike))
  additional.set("prefactor", @valuation.Real(prefactor))
  additional.set("kStar", @valuation.Real(past_fixings.to_double()))
}

///|
pub impl @observe.Observable for AnalyticDiscreteGeometricAveragePriceAsianHestonEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDiscreteGeometricAveragePriceAsianHestonEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDiscreteGeometricAveragePriceAsianHestonEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.DiscreteAveragingAsianOptionEngine for AnalyticDiscreteGeometricAveragePriceAsianHestonEngine with fn core(
  self,
) {
  self.engine
}
