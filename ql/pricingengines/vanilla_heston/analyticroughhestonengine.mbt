// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticroughhestonengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticroughhestonengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Colin Alberts

///|
/// Solver for the fractional Riccati equation of the rough Heston model.
#derive(Eq)
pub(all) enum Approximation {
  AdamsPredictorCorrector
  Pade
  Lifted
}

///|
/// Fourier engine for European vanilla options under rough Heston dynamics.
pub struct AnalyticRoughHestonEngine {
  priv base : @framework.GenericModelEngine[
    @equity.RoughHestonModel,
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv integration : Integration
  priv time_steps : Int32
  priv epsilon : Double
  priv alpha : Double
  priv approximation : Approximation
  priv n_factors : Int32
  priv mut evaluations : Int32
  priv mut cache_revision : UInt64
  priv chf_cache : Map[(UInt64, UInt64, UInt64), @complex.Complex]
  priv lifted_grid_cache : Map[UInt64, RoughLiftedGrid]
  priv mut unit_weights : @ode.RiemannLiouvilleWeights?
  priv mut fractional_weights : @ode.RiemannLiouvilleWeights?
}

///|
pub fn AnalyticRoughHestonEngine::new(
  model : @equity.RoughHestonModel,
  integration_order~ : Int32 = 128,
  time_steps~ : Int32 = 256,
  approximation~ : Approximation = AdamsPredictorCorrector,
  n_factors~ : Int32 = 20,
) -> Self raise @base.QlError {
  AnalyticRoughHestonEngine::with_integration(
    model,
    Integration::gauss_laguerre(integration_order~),
    time_steps~,
    approximation~,
    n_factors~,
  )
}

///|
pub fn AnalyticRoughHestonEngine::with_integration(
  model : @equity.RoughHestonModel,
  integration : Integration,
  time_steps~ : Int32 = 256,
  andersen_piterbarg_epsilon~ : Double = 1.0e-25,
  alpha~ : Double = -0.5,
  approximation~ : Approximation = AdamsPredictorCorrector,
  n_factors~ : Int32 = 20,
) -> Self raise @base.QlError {
  @base.ql_require(time_steps > 0, "at least one time step required")
  @base.ql_require(
    alpha > -1.0 && alpha < 0.0,
    "alpha (\{alpha}) must be in (-1, 0)",
  )
  @base.ql_require(n_factors > 0, "at least one lifted factor required")
  let base = @framework.GenericModelEngine::from_model(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
    model,
  )
  {
    base,
    integration,
    time_steps,
    epsilon: andersen_piterbarg_epsilon,
    alpha,
    approximation,
    n_factors,
    evaluations: 0,
    cache_revision: @observe.Observable::node(base).verify(),
    chf_cache: {},
    lifted_grid_cache: {},
    unit_weights: None,
    fractional_weights: None,
  }
}

///|
pub impl @observe.Observable for AnalyticRoughHestonEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticRoughHestonEngine with fn reset(
  self,
) {
  self.base.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticRoughHestonEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticRoughHestonEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @instruments.OneAssetOptionEngine for AnalyticRoughHestonEngine with fn core(
  self,
) {
  self.base.engine()
}

///|
fn AnalyticRoughHestonEngine::clear_caches(self : Self) -> Unit {
  self.chf_cache.clear()
  self.lifted_grid_cache.clear()
  self.unit_weights = None
  self.fractional_weights = None
}

///|
pub fn AnalyticRoughHestonEngine::update(self : Self) -> Unit {
  self.clear_caches()
  self.base.update()
  self.cache_revision = @observe.Observable::node(self).verify()
}

///|
/// The observer graph pulls model revisions at use time (K0046).
fn AnalyticRoughHestonEngine::refresh_caches(self : Self) -> Unit {
  let revision = @observe.Observable::node(self).verify()
  if revision != self.cache_revision {
    self.clear_caches()
    self.cache_revision = revision
  }
}

///|
fn rough_cache_key(value : Double) -> UInt64 {
  // The C++ map treats the two signed zeros as the same key.
  if value == 0.0 {
    0UL
  } else {
    value.reinterpret_as_uint64()
  }
}

///|
pub fn AnalyticRoughHestonEngine::number_of_evaluations(self : Self) -> Int32 {
  self.evaluations
}

///|
priv struct RoughRiccatiCoefficients {
  constant : @complex.Complex
  linear : @complex.Complex
  quadratic : Double
}

///|
fn RoughRiccatiCoefficients::evaluate(
  self : Self,
  value : @complex.Complex,
) -> @complex.Complex {
  self.constant + (self.linear + value.mul_real(self.quadratic)) * value
}

///|
fn rough_riccati_coefficients(
  model : @equity.RoughHestonModel,
  z : @complex.Complex,
) -> RoughRiccatiCoefficients raise {
  let kappa = model.kappa()
  let sigma = model.sigma()
  let rho = model.rho()
  let imaginary_unit = c(0.0, imag=1.0)
  {
    constant: z.mul_real(-0.5) * (z + imaginary_unit),
    linear: (imaginary_unit.mul_real(rho * sigma) * z).sub_real(kappa),
    quadratic: 0.5 * sigma * sigma,
  }
}

///|
fn AnalyticRoughHestonEngine::solve_adams_riccati(
  self : Self,
  model : @equity.RoughHestonModel,
  z : @complex.Complex,
  t : Double,
) -> Array[@complex.Complex] raise {
  let order = model.hurst() + 0.5
  let coefficients = rough_riccati_coefficients(model, z)
  @ode.FractionalAdams::new(order).solve(
    fn(_, value) raise { coefficients.evaluate(value) },
    c(0.0),
    t,
    self.time_steps,
  )
}

///|
fn AnalyticRoughHestonEngine::get_unit_weights(
  self : Self,
) -> @ode.RiemannLiouvilleWeights raise @base.QlError {
  if self.unit_weights is Some(weights) {
    return weights
  }
  let weights = @ode.RiemannLiouvilleWeights::new(1.0, self.time_steps)
  self.unit_weights = Some(weights)
  weights
}

///|
fn AnalyticRoughHestonEngine::get_fractional_weights(
  self : Self,
  alpha : Double,
) -> @ode.RiemannLiouvilleWeights raise @base.QlError {
  if self.fractional_weights is Some(weights) && weights.alpha() == alpha {
    return weights
  }
  let weights = @ode.RiemannLiouvilleWeights::new(alpha, self.time_steps)
  self.fractional_weights = Some(weights)
  weights
}

///|
fn AnalyticRoughHestonEngine::integrate_riccati_grid(
  self : Self,
  grid : ArrayView[@complex.Complex],
  dt : Double,
  order : Double,
  mean_reversion_level : Double,
  initial_variance : Double,
) -> @complex.Complex raise @base.QlError {
  self.get_unit_weights().integrate(grid, dt).mul_real(mean_reversion_level) +
  self
  .get_fractional_weights(1.0 - order)
  .integrate(grid, dt)
  .mul_real(initial_variance)
}

///|
priv struct RoughPadeCoefficients {
  p1 : @complex.Complex
  p2 : @complex.Complex
  p3 : @complex.Complex
  q1 : @complex.Complex
  q2 : @complex.Complex
  q3 : @complex.Complex
}

///|
/// Cofactor expansion of the three-by-three complex matching system.
fn rough_determinant(
  row1 : (@complex.Complex, @complex.Complex, @complex.Complex),
  row2 : (@complex.Complex, @complex.Complex, @complex.Complex),
  row3 : (@complex.Complex, @complex.Complex, @complex.Complex),
) -> @complex.Complex {
  let (a11, a12, a13) = row1
  let (a21, a22, a23) = row2
  let (a31, a32, a33) = row3
  a11 * (a22 * a33 - a23 * a32) -
  a12 * (a21 * a33 - a23 * a31) +
  a13 * (a21 * a32 - a22 * a31)
}

///|
fn rough_pade_coefficients(
  model : @equity.RoughHestonModel,
  z : @complex.Complex,
) -> RoughPadeCoefficients raise {
  let kappa = model.kappa()
  let sigma = model.sigma()
  let rho = model.rho()
  let order = model.hurst() + 0.5
  let riccati = rough_riccati_coefficients(model, z)
  if riccati.constant.abs() < 1.0e-14 {
    // The Riccati solution at z = 0 or z = -i is identically zero.
    let zero = c(0.0)
    return { p1: zero, p2: zero, p3: zero, q1: zero, q2: zero, q3: zero, }
  }

  let gamma = @distributions.GammaFunction::new()
  let gamma1 = gamma.value(1.0 + order)
  let gamma2 = gamma.value(1.0 + 2.0 * order)
  let gamma3 = gamma.value(1.0 + 3.0 * order)
  let b1 = riccati.constant.mul_real(1.0 / gamma1)
  let b2 = (riccati.linear * b1).mul_real(gamma1 / gamma2)
  let b3 = (riccati.linear * b2 + b1.mul_real(riccati.quadratic) * b1).mul_real(
    gamma2 / gamma3,
  )
  let beta1 = b1.div_real(sigma)
  let beta2 = b2.div_real(sigma * sigma)
  let beta3 = b3.div_real(sigma * sigma * sigma)

  let imaginary_unit = c(0.0, imag=1.0)
  let w = c(kappa / sigma) - imaginary_unit * z.mul_real(rho)
  let root = (z * (z + imaginary_unit) + w * w).sqrt()
  @base.ql_require(
    root.abs() > 1.0e-8,
    "Pade approximation is singular at z = \{z}; use the Adams predictor-corrector engine for this contour point",
  )
  let g0 = (w - root).div_real(sigma)
  // The reciprocal gamma is zero at its poles, including the Heston limit.
  let g1 = (-g0).mul_real(1.0 / gamma.value(1.0 - order)) / root
  let g2 = g0.mul_real(1.0 / gamma.value(1.0 - 2.0 * order)) / (root * root) +
    g1.mul_real(0.5 * sigma) * g1 / root
  let det = rough_determinant(
    (g0, g1, g2),
    (-beta1, g0, g1),
    (-beta2, -beta1, g0),
  )
  @base.ql_require(
    det.abs() > 1.0e-12,
    "Pade denominator system is ill-conditioned at z = \{z}; use the Adams predictor-corrector engine for this contour point",
  )
  let q1 = rough_determinant(
      (beta1, g1, g2),
      (beta2, g0, g1),
      (beta3, -beta1, g0),
    ) /
    det
  let q2 = rough_determinant(
      (g0, beta1, g2),
      (-beta1, beta2, g1),
      (-beta2, beta3, g0),
    ) /
    det
  let q3 = rough_determinant(
      (g0, g1, beta1),
      (-beta1, g0, beta2),
      (-beta2, -beta1, beta3),
    ) /
    det

  {
    p1: beta1,
    p2: beta2 + beta1 * q1,
    p3: beta3 + beta2 * q1 + beta1 * q2,
    q1,
    q2,
    q3,
  }
}

///|
fn RoughPadeCoefficients::evaluate(self : Self, y : Double) -> @complex.Complex {
  let numerator = (self.p1 + (self.p2 + self.p3.mul_real(y)).mul_real(y)).mul_real(
    y,
  )
  let denominator = (self.q1 + (self.q2 + self.q3.mul_real(y)).mul_real(y))
    .mul_real(y)
    .add_real(1.0)
  numerator / denominator
}

///|
fn rough_phi_function(
  order : Int32,
  theta : Double,
) -> Double raise @base.QlError {
  if theta < 1.0 {
    // Series for the entire function, avoiding cancellation at small decay.
    let mut term = 1.0
    for k in 2..<=order {
      term /= k.to_double()
    }
    let mut sum = term
    for m in 1..<24 {
      term *= -theta / (m + order).to_double()
      sum += term
      if term.abs() <= 1.0e-18 * sum.abs() {
        break
      }
    }
    return sum
  }
  let e = @core_math.expm1(-theta)
  match order {
    1 => -e / theta
    2 => (theta + e) / (theta * theta)
    3 => (0.5 * theta * theta - theta - e) / (theta * theta * theta)
    _ => @base.ql_fail("unsupported phi function order \{order}")
  }
}

///|
priv struct RoughLiftedFactor {
  weight : Double
  decay : Double
  weighted_decay : Double
  w0 : Double
  w1 : Double
  integral_weight : Double
}

///|
priv struct RoughLiftedGrid {
  factors : Array[RoughLiftedFactor]
  constant_weight : Double
  integral_f_weight : Double
  integral_delta_f_weight : Double
}

///|
fn AnalyticRoughHestonEngine::lifted_grid(
  self : Self,
  order : Double,
  t : Double,
) -> RoughLiftedGrid raise @base.QlError {
  let key = rough_cache_key(t)
  if self.lifted_grid_cache.get(key) is Some(grid) {
    return grid
  }
  let kernel = @ode.FractionalKernelApproximation::new(order, self.n_factors, t)
  let dt = t / self.time_steps.to_double()
  let rates = kernel.rates()
  let weights = kernel.weights()
  let factors = Array(capacity=kernel.size())
  let mut constant_weight = 0.0
  let mut integral_f_weight = 0.0
  let mut integral_delta_f_weight = 0.0
  for i in 0..<kernel.size() {
    let theta = rates[i] * dt
    let weight = weights[i]
    let phi1 = rough_phi_function(1, theta)
    let phi2 = rough_phi_function(2, theta)
    let phi3 = rough_phi_function(3, theta)
    let decay = @core_math.exp(-theta)
    let integral_weight = weight * dt * phi1
    factors.push({
      weight,
      decay,
      weighted_decay: weight * decay,
      w0: dt * (phi1 - phi2),
      w1: dt * phi2,
      integral_weight,
    })
    constant_weight += integral_weight
    integral_f_weight += weight * dt * dt * phi2
    integral_delta_f_weight += weight * dt * dt * phi3
  }
  let grid = {
    factors,
    constant_weight,
    integral_f_weight,
    integral_delta_f_weight,
  }
  self.lifted_grid_cache[key] = grid
  grid
}

///|
priv struct RoughLiftedSolution {
  psi : @complex.Complex
  f_integral : @complex.Complex
  psi_integral : @complex.Complex
}

///|
fn AnalyticRoughHestonEngine::solve_lifted_riccati(
  self : Self,
  model : @equity.RoughHestonModel,
  z : @complex.Complex,
  t : Double,
) -> RoughLiftedSolution raise {
  let grid = self.lifted_grid(model.hurst() + 0.5, t)
  let coefficients = rough_riccati_coefficients(model, z)
  let dt = t / self.time_steps.to_double()
  let factors = FixedArray::make(grid.factors.length(), c(0.0))
  let mut psi = c(0.0)
  let mut f = coefficients.evaluate(psi)
  let mut f_integral = c(0.0)
  let mut psi_integral = c(0.0)
  for _ in 0..<self.time_steps {
    let mut predicted = f.mul_real(grid.constant_weight)
    for i, factor in grid.factors {
      predicted = predicted + factors[i].mul_real(factor.weighted_decay)
    }
    let f_predicted = coefficients.evaluate(predicted)
    let mut step_integral = c(0.0)
    let mut psi_next = c(0.0)
    for i, factor in grid.factors {
      // Integrate the current state before advancing the factors.
      step_integral = step_integral +
        factors[i].mul_real(factor.integral_weight)
      factors[i] = factors[i].mul_real(factor.decay) +
        f.mul_real(factor.w0) +
        f_predicted.mul_real(factor.w1)
      psi_next = psi_next + factors[i].mul_real(factor.weight)
    }
    let f_next = coefficients.evaluate(psi_next)
    f_integral = f_integral + (f + f_next).mul_real(0.5 * dt)
    psi_integral = psi_integral +
      (
        step_integral +
        f.mul_real(grid.integral_f_weight) +
        (f_next - f).mul_real(grid.integral_delta_f_weight)
      )
    psi = psi_next
    f = f_next
  }
  { psi, f_integral, psi_integral, }
}

///|
#alias(riccatiSolution)
pub fn AnalyticRoughHestonEngine::riccati_solution(
  self : Self,
  z : @complex.Complex,
  t : Double,
) -> @complex.Complex raise {
  @base.ql_require(t > 0.0, "maturity must be positive")
  self.refresh_caches()
  let model = self.base.model().get()
  match self.approximation {
    AdamsPredictorCorrector =>
      self.solve_adams_riccati(model, z, t)[self.time_steps]
    Pade => {
      let sigma = model.sigma()
      let order = model.hurst() + 0.5
      rough_pade_coefficients(model, z).evaluate(
        sigma * @core_math.pow(t, order),
      )
    }
    Lifted => self.solve_lifted_riccati(model, z, t).psi
  }
}

///|
#alias(lnChF)
pub fn AnalyticRoughHestonEngine::ln_chf(
  self : Self,
  z : @complex.Complex,
  t : Double,
) -> @complex.Complex raise {
  self.refresh_caches()
  let model = self.base.model().get()
  let dt = t / self.time_steps.to_double()
  match self.approximation {
    AdamsPredictorCorrector => {
      let level = model.kappa() * model.theta()
      let v0 = model.v0()
      let order = model.hurst() + 0.5
      let grid = self.solve_adams_riccati(model, z, t)
      self.integrate_riccati_grid(grid[:], dt, order, level, v0)
    }
    Pade => {
      let level = model.kappa() * model.theta()
      let sigma = model.sigma()
      let v0 = model.v0()
      let order = model.hurst() + 0.5
      let coefficients = rough_pade_coefficients(model, z)
      let grid = Array::makei(self.time_steps + 1, j => {
        coefficients.evaluate(sigma * @core_math.pow(j.to_double() * dt, order))
      })
      self.integrate_riccati_grid(grid[:], dt, order, level, v0)
    }
    Lifted => {
      let solution = self.solve_lifted_riccati(model, z, t)
      solution.f_integral.mul_real(model.v0()) +
      solution.psi_integral.mul_real(model.kappa() * model.theta())
    }
  }
}

///|
/// Normalized characteristic function of the log forward moneyness.
#alias(chF)
pub fn AnalyticRoughHestonEngine::chf(
  self : Self,
  z : @complex.Complex,
  t : Double,
) -> @complex.Complex raise {
  self.refresh_caches()
  let key = (
    rough_cache_key(z.real()),
    rough_cache_key(z.imag()),
    rough_cache_key(t),
  )
  if self.chf_cache.get(key) is Some(value) {
    return value
  }
  let value = self.ln_chf(z, t).exp()
  self.chf_cache[key] = value
  value
}

///|
pub fn AnalyticRoughHestonEngine::price_vanilla_payoff_at_date(
  self : Self,
  payoff : @instruments.PlainVanillaPayoff,
  maturity : @time.Date,
) -> Double raise {
  let process = self.base.model().get().process()
  let spot = process.s0().get().value()
  let dq = @yield.YieldTermStructure::discount(
    process.dividend_yield().get(),
    maturity,
  )
  let risk_free = process.risk_free_rate().get()
  let dr = @yield.YieldTermStructure::discount(risk_free, maturity)
  let term = @curvebase.TermStructure::time_from_reference(risk_free, maturity)
  self.price_with_forward(payoff, term, spot * dq / dr)
}

///|
pub fn AnalyticRoughHestonEngine::price_vanilla_payoff(
  self : Self,
  payoff : @instruments.PlainVanillaPayoff,
  maturity : Double,
) -> Double raise {
  @base.ql_require(maturity > 0.0, "maturity must be positive")
  let process = self.base.model().get().process()
  let spot = process.s0().get().value()
  let dq = @yield.YieldTermStructure::discount_time(
    process.dividend_yield().get(),
    maturity,
  )
  let dr = @yield.YieldTermStructure::discount_time(
    process.risk_free_rate().get(),
    maturity,
  )
  self.price_with_forward(payoff, maturity, spot * dq / dr)
}

///|
fn AnalyticRoughHestonEngine::price_with_forward(
  self : Self,
  payoff : @instruments.PlainVanillaPayoff,
  maturity : Double,
  forward : Double,
) -> Double raise {
  @base.ql_require(maturity > 0.0, "maturity must be positive")
  let model = self.base.model().get()
  let process = model.process()
  let spot = process.s0().get().value()
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let dr = @yield.YieldTermStructure::discount_time(
    process.risk_free_rate().get(),
    maturity,
  )
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let kappa = model.kappa()
  let theta = model.theta()
  let sigma = model.sigma()
  let rho = model.rho()
  let v0 = model.v0()
  let order = model.hurst() + 0.5
  self.evaluations = 0

  // Decay estimate for the Andersen-Piterbarg integration contour.
  let decay = (1.0 - rho * rho).sqrt() /
    sigma *
    (
      v0 *
      @core_math.pow(maturity, 1.0 - order) /
      @distributions.GammaFunction::new().value(2.0 - order) +
      kappa * theta * maturity
    )
  let epsilon = self.epsilon * @base.M_PI / ((strike * forward).sqrt() * dr)
  let upper_bound = fn() raise {
    Integration::andersen_piterbarg_integration_limit(
      decay, epsilon, v0, maturity,
    )
  }

  let log_moneyness = @core_math.ln(forward / strike)
  let dampening = @core_math.exp(self.alpha * log_moneyness)
  let moment = self.chf(c(0.0, imag=self.alpha), maturity).real()
  @base.ql_require(
    moment > 0.0,
    "invalid characteristic function value; try to increase the number of fractional Riccati time steps",
  )
  let average_variance = -8.0 * @core_math.ln(moment) / maturity
  let control_value = @formulas.BlackCalculator::new(
    @valuation.Call,
    strike,
    forward,
    (average_variance * maturity).sqrt(),
  ).value()
  let scaling = (0.25 / (0.5 * average_variance * maturity).sqrt())
    .min(1000.0)
    .max(0.25)
  let integrand = fn(u : Double) raise {
    let z = c(u, imag=-self.alpha)
    let z_prime = c(u, imag=-self.alpha - 1.0)
    let black_chf = (z_prime * z_prime + c(-z_prime.imag(), imag=z_prime.real()))
      .mul_real(-0.5 * average_variance * maturity)
      .exp()
    let phi = self.chf(z_prime, maturity)
    // Discard the far tail once the numerical characteristic function diverges.
    let phi = if !phi.real().is_finite() ||
      !phi.imag().is_finite() ||
      phi.norm() > 1.0 {
      c(0.0)
    } else {
      phi
    }
    (c(0.0, imag=u * log_moneyness).exp() * (black_chf - phi) / (z * z_prime)).real() *
    dampening
  }
  let correction = forward /
    @base.M_PI *
    self.integration.calculate(
      decay,
      integrand,
      max_bound=upper_bound,
      scaling~,
    )
  self.evaluations += self.integration.number_of_evaluations()
  match @instruments.TypePayoff::option_type(payoff) {
    Call => (control_value + correction) * dr
    Put => (control_value + correction - (forward - strike)) * dr
  }
}

///|
pub fn AnalyticRoughHestonEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.base.get_arguments()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not an European option",
  )
  guard arguments.payoff is Some(raw_payoff) &&
    @instruments.as_plain_vanilla_payoff(raw_payoff) is Some(payoff) else {
    @base.ql_require(false, "non plain vanilla payoff given")
    return
  }
  let value = self.price_vanilla_payoff_at_date(payoff, exercise.last_date())
  self.base.get_results().instrument_results.set_values(value~)
}
