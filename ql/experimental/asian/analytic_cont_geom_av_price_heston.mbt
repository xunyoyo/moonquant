// Ported from QuantLib v1.44 ql/experimental/asian/analytic_cont_geom_av_price_heston.hpp.
// Ported from QuantLib v1.44 ql/experimental/asian/analytic_cont_geom_av_price_heston.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Jack Gillett

///|
/// Analytic engine for continuous geometric average price Asian options in the
/// Heston model, following Kim and Wee (2014).
pub struct AnalyticContinuousGeometricAveragePriceAsianHestonEngine {
  priv engine : @valuation.GenericEngine[
    @options.ContinuousAveragingAsianOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @heston.HestonProcess
  priv summation_cutoff : Int32
  priv xi_right_limit : Double
  priv integrator : @integrals.GaussLegendreIntegrator
  priv v0 : Double
  priv rho : Double
  priv kappa : Double
  priv theta : Double
  priv sigma : Double
  priv s0 : @observe.Handle[&@quotes.Quote]
  priv risk_free_rate : @observe.Handle[&@yield.YieldTermStructure]
  priv dividend_yield : @observe.Handle[&@yield.YieldTermStructure]
  priv a1 : Double
  priv a2 : Double
  priv mut a3 : Double
  priv mut a4 : Double
  priv mut a5 : Double
  priv mut f_lookup_table : @sorted_map.SortedMap[Int32, @complex.Complex]
}

///|
pub fn AnalyticContinuousGeometricAveragePriceAsianHestonEngine::new(
  process : @heston.HestonProcess,
  summation_cutoff~ : Int32 = 50,
  xi_right_limit~ : Double = 100.0,
) -> AnalyticContinuousGeometricAveragePriceAsianHestonEngine raise @base.QlError {
  let sigma = process.sigma()
  let engine = @valuation.GenericEngine::new(
    @options.ContinuousAveragingAsianOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  {
    engine,
    process,
    summation_cutoff,
    xi_right_limit,
    integrator: @integrals.GaussianQuadratureIntegrator::new(128),
    v0: process.v0(),
    rho: process.rho(),
    kappa: process.kappa(),
    theta: process.theta(),
    sigma,
    s0: process.s0(),
    risk_free_rate: process.risk_free_rate(),
    dividend_yield: process.dividend_yield(),
    a1: 2.0 * process.v0() / (sigma * sigma),
    a2: 2.0 * process.kappa() * process.theta() / (sigma * sigma),
    a3: 0.0,
    a4: 0.0,
    a5: 0.0,
    f_lookup_table: @sorted_map.SortedMap([]),
  }
}

///|
fn AnalyticContinuousGeometricAveragePriceAsianHestonEngine::heston_z1(
  self : AnalyticContinuousGeometricAveragePriceAsianHestonEngine,
  s : @complex.Complex,
  _w : @complex.Complex,
  maturity : Double,
) -> @complex.Complex {
  (s * s).mul_real((1.0 - self.rho * self.rho) / (2.0 * maturity * maturity))
}

///|
fn AnalyticContinuousGeometricAveragePriceAsianHestonEngine::heston_z2(
  self : AnalyticContinuousGeometricAveragePriceAsianHestonEngine,
  s : @complex.Complex,
  w : @complex.Complex,
  maturity : Double,
) -> @complex.Complex {
  s.mul_real(
    (2.0 * self.rho * self.kappa - self.sigma) / (2.0 * self.sigma * maturity),
  ) +
  (s * w).mul_real((1.0 - self.rho * self.rho) / maturity)
}

///|
fn AnalyticContinuousGeometricAveragePriceAsianHestonEngine::heston_z3(
  self : AnalyticContinuousGeometricAveragePriceAsianHestonEngine,
  s : @complex.Complex,
  w : @complex.Complex,
  maturity : Double,
) -> @complex.Complex {
  s.mul_real(self.rho / (self.sigma * maturity)) +
  w.mul_real(0.5 * (2.0 * self.rho * self.kappa - self.sigma) / self.sigma) +
  (w * w).mul_real(0.5 * (1.0 - self.rho * self.rho))
}

///|
fn AnalyticContinuousGeometricAveragePriceAsianHestonEngine::heston_z4(
  self : AnalyticContinuousGeometricAveragePriceAsianHestonEngine,
  w : @complex.Complex,
) -> @complex.Complex {
  w.mul_real(self.rho / self.sigma)
}

///|
fn AnalyticContinuousGeometricAveragePriceAsianHestonEngine::heston_f(
  self : AnalyticContinuousGeometricAveragePriceAsianHestonEngine,
  z1 : @complex.Complex,
  z2 : @complex.Complex,
  z3 : @complex.Complex,
  z4 : @complex.Complex,
  n : Int32,
  tau : Double,
) -> @complex.Complex {
  if n < 0 {
    return @complex.Complex::new(0.0)
  }
  if n == 0 {
    return @complex.Complex::new(1.0)
  }
  if n == 1 {
    return (z4.mul_real(-self.sigma * self.sigma) +
    @complex.Complex::new(self.kappa)).mul_real(0.5 * tau)
  }
  if self.f_lookup_table.get(n) is Some(value) {
    return value
  }
  let prefactor = -0.5 *
    self.sigma *
    self.sigma *
    tau *
    tau /
    (n.to_double() * (n - 1).to_double())
  let f_minus_2 = self.heston_f(z1, z2, z3, z4, n - 2, tau)
  let f_minus_3 = self.heston_f(z1, z2, z3, z4, n - 3, tau)
  let f_minus_4 = self.heston_f(z1, z2, z3, z4, n - 4, tau)
  let value = (z1.mul_real(tau * tau) * f_minus_4 +
  z2.mul_real(tau) * f_minus_3 +
  (
    z3 -
    @complex.Complex::new(
      0.5 * self.kappa * self.kappa / (self.sigma * self.sigma),
    )
  ) *
  f_minus_2).mul_real(prefactor)
  self.f_lookup_table.set(n, value)
  value
}

///|
fn AnalyticContinuousGeometricAveragePriceAsianHestonEngine::heston_f_sum(
  self : AnalyticContinuousGeometricAveragePriceAsianHestonEngine,
  z1 : @complex.Complex,
  z2 : @complex.Complex,
  z3 : @complex.Complex,
  z4 : @complex.Complex,
  tau : Double,
  cutoff : Int32,
) -> (@complex.Complex, @complex.Complex) {
  let mut sum = @complex.Complex::new(0.0)
  let mut weighted_sum = @complex.Complex::new(0.0)
  for i in 0..<cutoff {
    let value = self.heston_f(z1, z2, z3, z4, i, tau)
    sum = sum + value
    weighted_sum = weighted_sum + value.mul_real(i.to_double() / tau)
  }
  (sum, weighted_sum)
}

///|
pub fn AnalyticContinuousGeometricAveragePriceAsianHestonEngine::phi(
  self : AnalyticContinuousGeometricAveragePriceAsianHestonEngine,
  s : @complex.Complex,
  w : @complex.Complex,
  maturity : Double,
  t~ : Double = 0.0,
  cutoff~ : Int32 = 50,
) -> @complex.Complex {
  let tau = maturity - t
  let z1 = self.heston_z1(s, w, maturity)
  let z2 = self.heston_z2(s, w, maturity)
  let z3 = self.heston_z3(s, w, maturity)
  let z4 = self.heston_z4(w)
  self.f_lookup_table = @sorted_map.SortedMap([])
  let (f_sum, weighted_sum) = self.heston_f_sum(z1, z2, z3, z4, tau, cutoff)
  let exponent = (weighted_sum / f_sum).mul_real(-self.a1) +
    f_sum.log().mul_real(-self.a2) +
    s.mul_real(self.a3) +
    w.mul_real(self.a4) +
    @complex.Complex::new(self.a5)
  exponent.exp()
}

///|
fn AnalyticContinuousGeometricAveragePriceAsianHestonEngine::heston_discount_integrand(
  self : AnalyticContinuousGeometricAveragePriceAsianHestonEngine,
  t : Double,
  maturity : Double,
  u : Double,
) -> Double raise @base.QlError {
  let risk_free = self.risk_free_rate.get()
  let dividend = self.dividend_yield.get()
  let denominator = @math.ln(
      @yield.YieldTermStructure::discount_time(risk_free, t),
    ) -
    @math.ln(@yield.YieldTermStructure::discount_time(dividend, t))
  let u_dash = (0.5 + 0.00000001 + 0.5 * u) * (maturity - t) + t
  0.5 *
  (maturity - t) *
  (
    -@math.ln(@yield.YieldTermStructure::discount_time(risk_free, u_dash)) +
    @math.ln(@yield.YieldTermStructure::discount_time(dividend, u_dash)) +
    denominator
  )
}

///|
pub fn AnalyticContinuousGeometricAveragePriceAsianHestonEngine::calculate(
  self : AnalyticContinuousGeometricAveragePriceAsianHestonEngine,
) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let results = self.engine.get_results()
  @base.ql_require(
    arguments.average_type == Some(@instruments.Geometric),
    "not a geometric average option",
  )
  guard arguments.exercise is Some(exercise) else {
    @base.ql_fail("no exercise given")
  }
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not an European Option",
  )
  guard arguments.payoff is Some(payoff) else {
    @base.ql_fail("non-plain payoff given")
  }
  let plain_payoff = @instruments.as_plain_vanilla_payoff(payoff)
  @base.ql_require(plain_payoff is Some(_), "non-plain payoff given")
  let plain_payoff = plain_payoff.unwrap()
  let strike = @instruments.StrikedTypePayoff::strike(plain_payoff)
  let exercise_date = exercise.last_date()
  let expiry_time = @processes.StochasticProcess::time(
    self.process,
    exercise_date,
  )
  @base.ql_require(expiry_time >= 0.0, "Expiry Date cannot be in the past")
  let risk_free = self.risk_free_rate.get()
  let dividend = self.dividend_yield.get()
  let expiry_dcf = @yield.YieldTermStructure::discount_time(
    risk_free, expiry_time,
  )
  let expiry_dividend_discount = @yield.YieldTermStructure::discount_time(
    dividend, expiry_time,
  )
  let t = 0.0
  let maturity = expiry_time
  let tau = maturity - t
  let log_s0 = @math.ln(self.s0.get().value())
  let dcf = @yield.YieldTermStructure::discount_time(risk_free, maturity) /
    @yield.YieldTermStructure::discount_time(risk_free, t)
  let qdcf = @yield.YieldTermStructure::discount_time(dividend, maturity) /
    @yield.YieldTermStructure::discount_time(dividend, t)
  let integrated_dcf = @integrals.Integrator::integrate(
    self.integrator,
    fn(u) { self.heston_discount_integrand(t, maturity, u) },
    -1.0,
    1.0,
  )
  self.a3 = (tau * log_s0 + integrated_dcf) / maturity -
    self.kappa *
    self.theta *
    self.rho *
    tau *
    tau /
    (2.0 * self.sigma * maturity) -
    self.rho * tau * self.v0 / (self.sigma * maturity)
  self.a4 = log_s0 * qdcf / dcf -
    self.rho * self.v0 / self.sigma +
    self.rho * self.kappa * self.theta * tau / self.sigma
  self.a5 = (self.kappa * self.v0 + self.kappa * self.kappa * self.theta * tau) /
    (self.sigma * self.sigma)
  let term1 = 0.5 *
    (
      self
      .phi(
        @complex.Complex::new(1.0),
        @complex.Complex::new(0.0),
        maturity,
        t~,
        cutoff=self.summation_cutoff,
      )
      .real() -
      strike
    )
  let imaginary = @complex.Complex::new(0.0, imag=1.0)
  let term2_integral = @integrals.Integrator::integrate(
    self.integrator,
    fn(xi) {
      let xi_dash = (0.5 + 0.00000001 + 0.5 * xi) * self.xi_right_limit
      let inner1 = self.phi(
        @complex.Complex::new(1.0) + imaginary.mul_real(xi_dash),
        @complex.Complex::new(0.0),
        maturity,
        t~,
        cutoff=self.summation_cutoff,
      )
      let inner2 = self
        .phi(
          imaginary.mul_real(xi_dash),
          @complex.Complex::new(0.0),
          maturity,
          t~,
          cutoff=self.summation_cutoff,
        )
        .mul_real(-strike)
      let phase = imaginary.mul_real(-xi_dash * @math.ln(strike)).exp()
      let value = (inner1 + inner2) * phase / imaginary.mul_real(xi_dash)
      0.5 * self.xi_right_limit * value.real()
    },
    -1.0,
    1.0,
  )
  let term2 = term2_integral / 3.141592653589793
  let value = match @instruments.TypePayoff::option_type(plain_payoff) {
    @valuation.Call => expiry_dcf * (term1 + term2)
    @valuation.Put => expiry_dcf * (-term1 + term2)
  }
  results.instrument_results.set_values(value~)
  let additional = results.instrument_results.additional_results
  additional.set("dcf", @valuation.Real(expiry_dcf))
  additional.set("qf", @valuation.Real(expiry_dividend_discount))
  additional.set("s0", @valuation.Real(self.s0.get().value()))
  additional.set("strike", @valuation.Real(strike))
  additional.set("expiryTime", @valuation.Real(expiry_time))
  additional.set("exercise", @valuation.Date(exercise_date))
  additional.set("term1", @valuation.Real(term1))
  additional.set("term2", @valuation.Real(term2))
  additional.set("xiRightLimit", @valuation.Real(self.xi_right_limit))
  additional.set(
    "summationCutoff",
    @valuation.Real(self.summation_cutoff.to_double()),
  )
  additional.set("a1", @valuation.Real(self.a1))
  additional.set("a2", @valuation.Real(self.a2))
  additional.set("a3", @valuation.Real(self.a3))
  additional.set("a4", @valuation.Real(self.a4))
  additional.set("a5", @valuation.Real(self.a5))
}

///|
pub impl @observe.Observable for AnalyticContinuousGeometricAveragePriceAsianHestonEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticContinuousGeometricAveragePriceAsianHestonEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticContinuousGeometricAveragePriceAsianHestonEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.ContinuousAveragingAsianOptionEngine for AnalyticContinuousGeometricAveragePriceAsianHestonEngine with fn core(
  self,
) {
  self.engine
}
