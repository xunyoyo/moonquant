// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analytich1hwengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analytich1hwengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Klaus Spanderen

///|
/// H1-HW correction to the Heston-Hull-White characteristic function.
priv struct AnalyticH1HWAddOn {
  heston_model : @equity.HestonModel
  hull_white_model : @onefactormodels.HullWhite
  rho_sr : Double
  mut m : Double
}

///|
impl HestonAddOn for AnalyticH1HWAddOn with fn add_on_term(self, u, t, j) raise {
  let a = self.hull_white_model.a()
  let sigma = self.hull_white_model.sigma()
  let base = @complex.Complex::new(
    -self.m * u * u,
    imag=u * (self.m - 2.0 * self.m * (j - 1).to_double()),
  )
  base + h1hw_fj_term(self.heston_model, a, sigma, self.rho_sr, t, u, j)
}

///|
/// Analytic Heston-Hull-White engine using the H1-HW approximation.
pub struct AnalyticH1HWEngine {
  priv base : AnalyticHestonEngine
  priv heston_model : @equity.HestonModel
  priv hull_white_model : @onefactormodels.HullWhite
  priv add_on : AnalyticH1HWAddOn
  priv mut m : Double
  priv mut a : Double
  priv mut sigma : Double
}

///|
pub fn AnalyticH1HWEngine::new(
  model : @equity.HestonModel,
  hull_white_model : @onefactormodels.HullWhite,
  rho_sr : Double,
  integration_order~ : Int32 = 144,
) -> Self raise @base.QlError {
  @base.ql_require(
    rho_sr >= 0.0,
    "Fourier integration is not stable if the equity interest rate correlation is negative",
  )
  let add_on = AnalyticH1HWAddOn::{
    heston_model: model,
    hull_white_model,
    rho_sr,
    m: 0.0,
  }
  let base = AnalyticHestonEngine::with_integration(
    model,
    Gatheral,
    @integrals.FourierIntegration::gauss_laguerre(integration_order~),
    add_on~,
  )
  @observe.Observable::node(base).register_with(
    @observe.Observable::node(hull_white_model),
  )
  let parameters = @models.CalibratedModel::params(hull_white_model)
  {
    base,
    heston_model: model,
    hull_white_model,
    add_on,
    m: 0.0,
    a: parameters[0],
    sigma: parameters[1],
  }
}

///|
pub fn AnalyticH1HWEngine::with_tolerance(
  model : @equity.HestonModel,
  hull_white_model : @onefactormodels.HullWhite,
  rho_sr : Double,
  relative_tolerance : Double,
  max_evaluations : Int32,
) -> Self raise @base.QlError {
  @base.ql_require(
    rho_sr >= 0.0,
    "Fourier integration is not stable if the equity interest rate correlation is negative",
  )
  let add_on = AnalyticH1HWAddOn::{
    heston_model: model,
    hull_white_model,
    rho_sr,
    m: 0.0,
  }
  let base = AnalyticHestonEngine::with_integration(
    model,
    Gatheral,
    @integrals.FourierIntegration::gauss_lobatto(
      relative_tolerance,
      @base.null(),
      max_evaluations~,
    ),
    add_on~,
  )
  @observe.Observable::node(base).register_with(
    @observe.Observable::node(hull_white_model),
  )
  let parameters = @models.CalibratedModel::params(hull_white_model)
  {
    base,
    heston_model: model,
    hull_white_model,
    add_on,
    m: 0.0,
    a: parameters[0],
    sigma: parameters[1],
  }
}

///|
pub fn AnalyticH1HWEngine::update(self : Self) -> Unit {
  self.refresh_hull_white_parameters()
  @instruments.OneAssetOptionEngine::core(self.base).update()
}

///|
fn AnalyticH1HWEngine::refresh_hull_white_parameters(self : Self) -> Unit {
  let parameters = @models.CalibratedModel::params(self.hull_white_model)
  self.a = parameters[0]
  self.sigma = parameters[1]
  self.add_on.m = self.m
}

///|
pub fn AnalyticH1HWEngine::calculate(self : Self) -> Unit raise {
  self.refresh_hull_white_parameters()
  let arguments = @instruments.OneAssetOptionEngine::core(self.base).get_arguments()
  let exercise = arguments.exercise.unwrap()
  let process = self.heston_model.process()
  let t = @processes.StochasticProcess::time(
    process,
    @valuation.Exercise::last_date(exercise),
  )
  self.m = h1hw_hull_white_variance(self.a, self.sigma, t)
  self.add_on.m = self.m
  self.base.calculate()
}

///|
/// Returns the number of Fourier evaluations performed by the base engine.
pub fn AnalyticH1HWEngine::number_of_evaluations(self : Self) -> Int32 {
  self.base.number_of_evaluations()
}

///|
/// Evaluates the inherited normalized Heston characteristic function.
pub fn AnalyticH1HWEngine::chf(
  self : Self,
  z : @complex.Complex,
  t : Double,
) -> @complex.Complex raise {
  self.base.chf(z, t)
}

///|
/// Evaluates the inherited log normalized Heston characteristic function.
pub fn AnalyticH1HWEngine::ln_chf(
  self : Self,
  z : @complex.Complex,
  t : Double,
) -> @complex.Complex raise {
  self.base.ln_chf(z, t)
}

///|
/// Prices the inherited unit call payoff for the given strike.
pub fn AnalyticH1HWEngine::operator(
  self : Self,
  strike : Double,
) -> Double raise {
  self.base.operator(strike)
}

///|
/// Prices a plain-vanilla payoff at a maturity time.
pub fn AnalyticH1HWEngine::price_vanilla_payoff(
  self : Self,
  payoff : @instruments.PlainVanillaPayoff,
  maturity : Double,
) -> Double raise {
  self.base.price_vanilla_payoff(payoff, maturity)
}

///|
/// Prices a plain-vanilla payoff at a maturity date.
pub fn AnalyticH1HWEngine::price_vanilla_payoff_at_date(
  self : Self,
  payoff : @instruments.PlainVanillaPayoff,
  maturity : @time.Date,
) -> Double raise {
  self.base.price_vanilla_payoff_at_date(payoff, maturity)
}

///|
/// Selects the inherited Heston control-variate formula.
pub fn AnalyticH1HWEngine::optimal_control_variate(
  t : Double,
  v0 : Double,
  kappa : Double,
  theta : Double,
  sigma : Double,
  rho : Double,
) -> ComplexLogFormula {
  AnalyticHestonEngine::optimal_control_variate(t, v0, kappa, theta, sigma, rho)
}

///|
pub impl @observe.Observable for AnalyticH1HWEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticH1HWEngine with fn reset(
  self,
) {
  @valuation.AbstractPricingEngine::reset(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticH1HWEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticH1HWEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @instruments.OneAssetOptionEngine for AnalyticH1HWEngine with fn core(
  self,
) {
  @instruments.OneAssetOptionEngine::core(self.base)
}

///|
fn h1hw_hull_white_variance(a : Double, sigma : Double, t : Double) -> Double {
  if a * t > @core_math.pow(@base.QL_EPSILON, 0.25) {
    sigma *
    sigma /
    (2.0 * a * a) *
    (
      t +
      2.0 / a * @core_math.exp(-a * t) -
      1.0 / (2.0 * a) * @core_math.exp(-2.0 * a * t) -
      3.0 / (2.0 * a)
    )
  } else {
    0.5 *
    sigma *
    sigma *
    t *
    t *
    t *
    (1.0 / 3.0 - 0.25 * a * t + 7.0 / 60.0 * a * a * t * t)
  }
}

///|
fn h1hw_fj_term(
  heston_model : @equity.HestonModel,
  a_hw : Double,
  sigma_hw : Double,
  rho_sr : Double,
  term : Double,
  u : Double,
  j : Int32,
) -> @complex.Complex raise {
  let v0 = heston_model.v0()
  let kappa = heston_model.kappa()
  let theta = heston_model.theta()
  let gamma = heston_model.sigma()
  let gamma2 = gamma * gamma
  let d = 4.0 * kappa * theta / gamma2
  let mut a : Double = 0.0
  let mut b : Double = 0.0
  let mut c : Double = 0.0
  if 8.0 * kappa * theta / gamma2 > 1.0 {
    a = (theta - gamma2 / (8.0 * kappa)).sqrt()
    b = v0.sqrt() - a
    c = -@core_math.ln(
      (h1hw_lambda_approx(1.0, v0, kappa, theta, gamma) - a) / b,
    )
  } else {
    let gamma_function = @distributions.GammaFunction::new()
    a = (gamma2 / (2.0 * kappa)).sqrt() *
      @core_math.exp(
        gamma_function.log_value(0.5 * (d + 1.0)) -
        gamma_function.log_value(0.5 * d),
      )
    let t1 = 0.0
    let t2 = 1.0 / kappa
    let lambda_t1 = v0.sqrt()
    let lambda_t2 = h1hw_lambda(t2, v0, kappa, theta, gamma, d)
    c = @core_math.ln((lambda_t2 - a) / (lambda_t1 - a)) / (t1 - t2)
    b = @core_math.exp(c * t1) * (lambda_t1 - a)
  }
  let lambda = a_hw
  let complex_u = @complex.Complex::new(u * u, imag=if j == 1 { -u } else { u })
  let exponential_term = b / c * (1.0 - @core_math.exp(-c * term)) +
    a * term +
    a / lambda * (@core_math.exp(-lambda * term) - 1.0) +
    b /
    (c - lambda) *
    @core_math.exp(-c * term) *
    (1.0 - @core_math.exp(-term * (lambda - c)))
  complex_u
  .mul_real(-1.0 / lambda * exponential_term)
  .mul_real(sigma_hw * rho_sr)
}

///|
fn h1hw_c(t : Double, kappa : Double, gamma : Double) -> Double {
  gamma * gamma / (4.0 * kappa) * (1.0 - @core_math.exp(-kappa * t))
}

///|
fn h1hw_noncentrality(
  t : Double,
  v0 : Double,
  kappa : Double,
  gamma : Double,
) -> Double {
  4.0 *
  kappa *
  v0 *
  @core_math.exp(-kappa * t) /
  (gamma * gamma * (1.0 - @core_math.exp(-kappa * t)))
}

///|
fn h1hw_lambda_approx(
  t : Double,
  v0 : Double,
  kappa : Double,
  theta : Double,
  gamma : Double,
) -> Double {
  let c = h1hw_c(t, kappa, gamma)
  let lambda = h1hw_noncentrality(t, v0, kappa, gamma)
  let d = 4.0 * kappa * theta / (gamma * gamma)
  (c * (lambda - 1.0) + c * d * (1.0 + 1.0 / (2.0 * (d + lambda)))).sqrt()
}

///|
fn h1hw_lambda(
  t : Double,
  v0 : Double,
  kappa : Double,
  theta : Double,
  gamma : Double,
  d : Double,
) -> Double raise {
  let gamma_function = @distributions.GammaFunction::new()
  let lambda_t = h1hw_noncentrality(t, v0, kappa, gamma)
  let c = h1hw_c(t, kappa, gamma)
  let mut i = 0
  let mut sum = 0.0
  let mut term = 1.0
  let mut running = true
  while running {
    let k = i.to_double()
    term = @core_math.exp(
      k * @core_math.ln(0.5 * lambda_t) +
      gamma_function.log_value(0.5 * (1.0 + d) + k) -
      gamma_function.log_value(k + 1.0) -
      gamma_function.log_value(0.5 * d + k),
    )
    sum += term
    if term > 1.1920928955078125e-7 {
      i += 1
      running = i < 1000
    } else {
      running = false
    }
  }
  @base.ql_require(i < 1000, "can not calculate Lambda")
  sum * (2.0 * c).sqrt() * @core_math.exp(-0.5 * lambda_t)
}
