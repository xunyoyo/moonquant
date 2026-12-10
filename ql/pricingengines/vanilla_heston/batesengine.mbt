// Ported from QuantLib v1.44 ql/pricingengines/vanilla/batesengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/batesengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 Klaus Spanderen
// Copyright (C) 2007 StatPro Italia srl

///|
/// Log-normal jump contribution to the Heston characteristic function.
priv struct BatesAddOn {
  model : @equity.BatesModel
}

///|
impl HestonAddOn for BatesAddOn with fn add_on_term(self, phi, t, j) raise {
  let nu = self.model.nu()
  let delta2 = 0.5 * self.model.delta() * self.model.delta()
  let lambda = self.model.lambda()
  let i = if j == 1 { 1.0 } else { 0.0 }
  let g = @complex.Complex::new(i, imag=phi)
  let exponent = @complex.Complex::new(nu) * g + (g * g).mul_real(delta2)
  let correction = @core_math.exp(nu + delta2) - 1.0
  (exponent.exp().sub_real(1.0) - g.mul_real(correction)).mul_real(t * lambda)
}

///|
/// Deterministic intensity contribution layered on the Bates jump term.
priv struct BatesDetJumpAddOn {
  model : @equity.BatesDetJumpModel
}

///|
impl HestonAddOn for BatesDetJumpAddOn with fn add_on_term(self, phi, t, j) raise {
  let lambda = self.model.lambda()
  let kappa_lambda = self.model.kappa_lambda()
  let theta_lambda = self.model.theta_lambda()
  let i = if j == 1 { 1.0 } else { 0.0 }
  let g = @complex.Complex::new(i, imag=phi)
  let delta2 = 0.5 * self.model.delta() * self.model.delta()
  let jump = (@complex.Complex::new(self.model.nu()) * g +
    (g * g).mul_real(delta2))
    .exp()
    .sub_real(1.0) -
    g.mul_real(@core_math.exp(self.model.nu() + delta2) - 1.0)
  let l = jump.mul_real(t * lambda)
  scale_deterministic_intensity(l, lambda, kappa_lambda, theta_lambda, t)
}

///|
/// Double-exponential jump contribution to the Heston characteristic function.
priv struct BatesDoubleExpAddOn {
  model : @equity.BatesDoubleExpModel
}

///|
impl HestonAddOn for BatesDoubleExpAddOn with fn add_on_term(self, phi, t, j) {
  let p = self.model.p()
  let q = 1.0 - p
  let nu_down = self.model.nu_down()
  let nu_up = self.model.nu_up()
  let lambda = self.model.lambda()
  let i = if j == 1 { 1.0 } else { 0.0 }
  let g = @complex.Complex::new(i, imag=phi)
  let up = @complex.Complex::real_div(
    p,
    @complex.Complex::new(1.0) - g.mul_real(nu_up),
  )
  let down = @complex.Complex::real_div(
    q,
    @complex.Complex::new(1.0) + g.mul_real(nu_down),
  )
  let expectation = p / (1.0 - nu_up) + q / (1.0 + nu_down) - 1.0
  (up + down - @complex.Complex::new(1.0) - g.mul_real(expectation)).mul_real(
    t * lambda,
  )
}

///|
/// Deterministic intensity contribution for double-exponential jumps.
priv struct BatesDoubleExpDetJumpAddOn {
  model : @equity.BatesDoubleExpDetJumpModel
}

///|
impl HestonAddOn for BatesDoubleExpDetJumpAddOn with fn add_on_term(
  self,
  phi,
  t,
  j,
) {
  let p = self.model.p()
  let q = 1.0 - p
  let nu_down = self.model.nu_down()
  let nu_up = self.model.nu_up()
  let lambda = self.model.lambda()
  let i = if j == 1 { 1.0 } else { 0.0 }
  let g = @complex.Complex::new(i, imag=phi)
  let up = @complex.Complex::real_div(
    p,
    @complex.Complex::new(1.0) - g.mul_real(nu_up),
  )
  let down = @complex.Complex::real_div(
    q,
    @complex.Complex::new(1.0) + g.mul_real(nu_down),
  )
  let expectation = p / (1.0 - nu_up) + q / (1.0 + nu_down) - 1.0
  let l = (up + down - @complex.Complex::new(1.0) - g.mul_real(expectation)).mul_real(
    t * lambda,
  )
  scale_deterministic_intensity(
    l,
    lambda,
    self.model.kappa_lambda(),
    self.model.theta_lambda(),
    t,
  )
}

///|
fn scale_deterministic_intensity(
  l : @complex.Complex,
  lambda : Double,
  kappa_lambda : Double,
  theta_lambda : Double,
  t : Double,
) -> @complex.Complex {
  let decay = @core_math.exp(-kappa_lambda * t)
  let kt = kappa_lambda * t
  l.mul_real(
    (kt - 1.0 + decay) * theta_lambda / (kt * lambda) + (1.0 - decay) / kt,
  )
}

///|
/// Fourier engine for the Bates log-normal jump model.
pub struct BatesEngine {
  priv base : AnalyticHestonEngine
  priv add_on : BatesAddOn
}

///|
pub fn BatesEngine::new(
  model : @equity.BatesModel,
  integration_order~ : Int32 = 144,
) -> Self raise @base.QlError {
  let add_on = BatesAddOn::{ model, }
  let base = AnalyticHestonEngine::with_integration(
    model.heston_model(),
    Gatheral,
    @integrals.FourierIntegration::gauss_laguerre(integration_order~),
    add_on~,
  )
  { base, add_on, }
}

///|
pub fn BatesEngine::with_tolerance(
  model : @equity.BatesModel,
  relative_tolerance : Double,
  max_evaluations : Int32,
) -> Self raise @base.QlError {
  let add_on = BatesAddOn::{ model, }
  let base = AnalyticHestonEngine::with_integration(
    model.heston_model(),
    Gatheral,
    @integrals.FourierIntegration::gauss_lobatto(
      relative_tolerance,
      @base.null(),
      max_evaluations~,
    ),
    add_on~,
  )
  { base, add_on, }
}

///|
pub impl @observe.Observable for BatesEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for BatesEngine with fn reset(self) {
  @valuation.AbstractPricingEngine::reset(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for BatesEngine with fn calculate(
  self,
) raise {
  self.base.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for BatesEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @instruments.OneAssetOptionEngine for BatesEngine with fn core(self) {
  @instruments.OneAssetOptionEngine::core(self.base)
}

///|
/// Fourier engine for the Bates model with deterministic jump intensity.
pub struct BatesDetJumpEngine {
  priv base : AnalyticHestonEngine
  priv add_on : BatesDetJumpAddOn
}

///|
pub fn BatesDetJumpEngine::new(
  model : @equity.BatesDetJumpModel,
  integration_order~ : Int32 = 144,
) -> Self raise @base.QlError {
  let add_on = BatesDetJumpAddOn::{ model, }
  let base = AnalyticHestonEngine::with_integration(
    model.heston_model(),
    Gatheral,
    @integrals.FourierIntegration::gauss_laguerre(integration_order~),
    add_on~,
  )
  { base, add_on, }
}

///|
pub fn BatesDetJumpEngine::with_tolerance(
  model : @equity.BatesDetJumpModel,
  relative_tolerance : Double,
  max_evaluations : Int32,
) -> Self raise @base.QlError {
  let add_on = BatesDetJumpAddOn::{ model, }
  let base = AnalyticHestonEngine::with_integration(
    model.heston_model(),
    Gatheral,
    @integrals.FourierIntegration::gauss_lobatto(
      relative_tolerance,
      @base.null(),
      max_evaluations~,
    ),
    add_on~,
  )
  { base, add_on, }
}

///|
pub impl @observe.Observable for BatesDetJumpEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for BatesDetJumpEngine with fn reset(
  self,
) {
  @valuation.AbstractPricingEngine::reset(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for BatesDetJumpEngine with fn calculate(
  self,
) raise {
  self.base.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for BatesDetJumpEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @instruments.OneAssetOptionEngine for BatesDetJumpEngine with fn core(
  self,
) {
  @instruments.OneAssetOptionEngine::core(self.base)
}

///|
/// Fourier engine for the double-exponential Bates jump model.
pub struct BatesDoubleExpEngine {
  priv base : AnalyticHestonEngine
  priv add_on : BatesDoubleExpAddOn
}

///|
pub fn BatesDoubleExpEngine::new(
  model : @equity.BatesDoubleExpModel,
  integration_order~ : Int32 = 144,
) -> Self raise @base.QlError {
  let add_on = BatesDoubleExpAddOn::{ model, }
  let base = AnalyticHestonEngine::with_integration(
    model.heston_model(),
    Gatheral,
    @integrals.FourierIntegration::gauss_laguerre(integration_order~),
    add_on~,
  )
  { base, add_on, }
}

///|
pub fn BatesDoubleExpEngine::with_tolerance(
  model : @equity.BatesDoubleExpModel,
  relative_tolerance : Double,
  max_evaluations : Int32,
) -> Self raise @base.QlError {
  let add_on = BatesDoubleExpAddOn::{ model, }
  let base = AnalyticHestonEngine::with_integration(
    model.heston_model(),
    Gatheral,
    @integrals.FourierIntegration::gauss_lobatto(
      relative_tolerance,
      @base.null(),
      max_evaluations~,
    ),
    add_on~,
  )
  { base, add_on, }
}

///|
pub impl @observe.Observable for BatesDoubleExpEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for BatesDoubleExpEngine with fn reset(
  self,
) {
  @valuation.AbstractPricingEngine::reset(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for BatesDoubleExpEngine with fn calculate(
  self,
) raise {
  self.base.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for BatesDoubleExpEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @instruments.OneAssetOptionEngine for BatesDoubleExpEngine with fn core(
  self,
) {
  @instruments.OneAssetOptionEngine::core(self.base)
}

///|
/// Fourier engine for the double-exponential model with deterministic intensity.
pub struct BatesDoubleExpDetJumpEngine {
  priv base : AnalyticHestonEngine
  priv add_on : BatesDoubleExpDetJumpAddOn
}

///|
pub fn BatesDoubleExpDetJumpEngine::new(
  model : @equity.BatesDoubleExpDetJumpModel,
  integration_order~ : Int32 = 144,
) -> Self raise @base.QlError {
  let add_on = BatesDoubleExpDetJumpAddOn::{ model, }
  let base = AnalyticHestonEngine::with_integration(
    model.heston_model(),
    Gatheral,
    @integrals.FourierIntegration::gauss_laguerre(integration_order~),
    add_on~,
  )
  { base, add_on, }
}

///|
pub fn BatesDoubleExpDetJumpEngine::with_tolerance(
  model : @equity.BatesDoubleExpDetJumpModel,
  relative_tolerance : Double,
  max_evaluations : Int32,
) -> Self raise @base.QlError {
  let add_on = BatesDoubleExpDetJumpAddOn::{ model, }
  let base = AnalyticHestonEngine::with_integration(
    model.heston_model(),
    Gatheral,
    @integrals.FourierIntegration::gauss_lobatto(
      relative_tolerance,
      @base.null(),
      max_evaluations~,
    ),
    add_on~,
  )
  { base, add_on, }
}

///|
pub impl @observe.Observable for BatesDoubleExpDetJumpEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for BatesDoubleExpDetJumpEngine with fn reset(
  self,
) {
  @valuation.AbstractPricingEngine::reset(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for BatesDoubleExpDetJumpEngine with fn calculate(
  self,
) raise {
  self.base.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for BatesDoubleExpDetJumpEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @instruments.OneAssetOptionEngine for BatesDoubleExpDetJumpEngine with fn core(
  self,
) {
  @instruments.OneAssetOptionEngine::core(self.base)
}

///|
/// Returns the number of Fourier evaluations performed by the base engine.
pub fn BatesEngine::number_of_evaluations(self : Self) -> Int32 {
  self.base.number_of_evaluations()
}

///|
/// Evaluates the inherited normalized Heston characteristic function.
pub fn BatesEngine::chf(
  self : Self,
  z : @complex.Complex,
  t : Double,
) -> @complex.Complex raise {
  self.base.chf(z, t)
}

///|
/// Evaluates the inherited log normalized Heston characteristic function.
pub fn BatesEngine::ln_chf(
  self : Self,
  z : @complex.Complex,
  t : Double,
) -> @complex.Complex raise {
  self.base.ln_chf(z, t)
}

///|
/// Prices a unit call payoff at the given strike.
pub fn BatesEngine::operator(self : Self, strike : Double) -> Double raise {
  self.base.operator(strike)
}

///|
/// Prices a plain-vanilla payoff at a maturity time.
pub fn BatesEngine::price_vanilla_payoff(
  self : Self,
  payoff : @instruments.PlainVanillaPayoff,
  maturity : Double,
) -> Double raise {
  self.base.price_vanilla_payoff(payoff, maturity)
}

///|
/// Prices a plain-vanilla payoff at a maturity date.
pub fn BatesEngine::price_vanilla_payoff_at_date(
  self : Self,
  payoff : @instruments.PlainVanillaPayoff,
  maturity : @time.Date,
) -> Double raise {
  self.base.price_vanilla_payoff_at_date(payoff, maturity)
}

///|
/// Selects the inherited Heston control-variate formula.
pub fn BatesEngine::optimal_control_variate(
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
/// Returns the number of Fourier evaluations performed by the base engine.
pub fn BatesDetJumpEngine::number_of_evaluations(self : Self) -> Int32 {
  self.base.number_of_evaluations()
}

///|
/// Evaluates the inherited normalized Heston characteristic function.
pub fn BatesDetJumpEngine::chf(
  self : Self,
  z : @complex.Complex,
  t : Double,
) -> @complex.Complex raise {
  self.base.chf(z, t)
}

///|
/// Evaluates the inherited log normalized Heston characteristic function.
pub fn BatesDetJumpEngine::ln_chf(
  self : Self,
  z : @complex.Complex,
  t : Double,
) -> @complex.Complex raise {
  self.base.ln_chf(z, t)
}

///|
/// Prices a unit call payoff at the given strike.
pub fn BatesDetJumpEngine::operator(
  self : Self,
  strike : Double,
) -> Double raise {
  self.base.operator(strike)
}

///|
/// Prices a plain-vanilla payoff at a maturity time.
pub fn BatesDetJumpEngine::price_vanilla_payoff(
  self : Self,
  payoff : @instruments.PlainVanillaPayoff,
  maturity : Double,
) -> Double raise {
  self.base.price_vanilla_payoff(payoff, maturity)
}

///|
/// Prices a plain-vanilla payoff at a maturity date.
pub fn BatesDetJumpEngine::price_vanilla_payoff_at_date(
  self : Self,
  payoff : @instruments.PlainVanillaPayoff,
  maturity : @time.Date,
) -> Double raise {
  self.base.price_vanilla_payoff_at_date(payoff, maturity)
}

///|
/// Selects the inherited Heston control-variate formula.
pub fn BatesDetJumpEngine::optimal_control_variate(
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
/// Returns the number of Fourier evaluations performed by the base engine.
pub fn BatesDoubleExpEngine::number_of_evaluations(self : Self) -> Int32 {
  self.base.number_of_evaluations()
}

///|
/// Evaluates the inherited normalized Heston characteristic function.
pub fn BatesDoubleExpEngine::chf(
  self : Self,
  z : @complex.Complex,
  t : Double,
) -> @complex.Complex raise {
  self.base.chf(z, t)
}

///|
/// Evaluates the inherited log normalized Heston characteristic function.
pub fn BatesDoubleExpEngine::ln_chf(
  self : Self,
  z : @complex.Complex,
  t : Double,
) -> @complex.Complex raise {
  self.base.ln_chf(z, t)
}

///|
/// Prices a unit call payoff at the given strike.
pub fn BatesDoubleExpEngine::operator(
  self : Self,
  strike : Double,
) -> Double raise {
  self.base.operator(strike)
}

///|
/// Prices a plain-vanilla payoff at a maturity time.
pub fn BatesDoubleExpEngine::price_vanilla_payoff(
  self : Self,
  payoff : @instruments.PlainVanillaPayoff,
  maturity : Double,
) -> Double raise {
  self.base.price_vanilla_payoff(payoff, maturity)
}

///|
/// Prices a plain-vanilla payoff at a maturity date.
pub fn BatesDoubleExpEngine::price_vanilla_payoff_at_date(
  self : Self,
  payoff : @instruments.PlainVanillaPayoff,
  maturity : @time.Date,
) -> Double raise {
  self.base.price_vanilla_payoff_at_date(payoff, maturity)
}

///|
/// Selects the inherited Heston control-variate formula.
pub fn BatesDoubleExpEngine::optimal_control_variate(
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
/// Returns the number of Fourier evaluations performed by the base engine.
pub fn BatesDoubleExpDetJumpEngine::number_of_evaluations(self : Self) -> Int32 {
  self.base.number_of_evaluations()
}

///|
/// Evaluates the inherited normalized Heston characteristic function.
pub fn BatesDoubleExpDetJumpEngine::chf(
  self : Self,
  z : @complex.Complex,
  t : Double,
) -> @complex.Complex raise {
  self.base.chf(z, t)
}

///|
/// Evaluates the inherited log normalized Heston characteristic function.
pub fn BatesDoubleExpDetJumpEngine::ln_chf(
  self : Self,
  z : @complex.Complex,
  t : Double,
) -> @complex.Complex raise {
  self.base.ln_chf(z, t)
}

///|
/// Prices a unit call payoff at the given strike.
pub fn BatesDoubleExpDetJumpEngine::operator(
  self : Self,
  strike : Double,
) -> Double raise {
  self.base.operator(strike)
}

///|
/// Prices a plain-vanilla payoff at a maturity time.
pub fn BatesDoubleExpDetJumpEngine::price_vanilla_payoff(
  self : Self,
  payoff : @instruments.PlainVanillaPayoff,
  maturity : Double,
) -> Double raise {
  self.base.price_vanilla_payoff(payoff, maturity)
}

///|
/// Prices a plain-vanilla payoff at a maturity date.
pub fn BatesDoubleExpDetJumpEngine::price_vanilla_payoff_at_date(
  self : Self,
  payoff : @instruments.PlainVanillaPayoff,
  maturity : @time.Date,
) -> Double raise {
  self.base.price_vanilla_payoff_at_date(payoff, maturity)
}

///|
/// Selects the inherited Heston control-variate formula.
pub fn BatesDoubleExpDetJumpEngine::optimal_control_variate(
  t : Double,
  v0 : Double,
  kappa : Double,
  theta : Double,
  sigma : Double,
  rho : Double,
) -> ComplexLogFormula {
  AnalyticHestonEngine::optimal_control_variate(t, v0, kappa, theta, sigma, rho)
}
