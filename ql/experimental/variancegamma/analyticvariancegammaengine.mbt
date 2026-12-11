// Ported from QuantLib v1.44 ql/experimental/variancegamma/analyticvariancegammaengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/variancegamma/analyticvariancegammaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Adrian O' Neill

///|
/// Prices European options by integrating conditional Black–Scholes values.
pub struct VarianceGammaEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : VarianceGammaProcess
  priv absolute_error : Double
}

///|
pub fn VarianceGammaEngine::new(
  process : VarianceGammaProcess,
  absolute_error~ : Double = 1.0e-5,
) -> VarianceGammaEngine raise @base.QlError {
  @base.ql_require(absolute_error > 0.0, "absolute error must be positive")
  let engine = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, absolute_error, }
}

///|
pub fn VarianceGammaEngine::calculate(self : VarianceGammaEngine) -> Unit raise {
  let arguments = self.engine.get_arguments()
  // D0317: the C++ calculation dereferences the exercise unconditionally.
  guard arguments.exercise is Some(exercise) else {
    @base.ql_fail("VarianceGammaEngine::calculate: missing exercise")
  }
  @base.ql_require(
    @valuation.Exercise::type_(exercise) == @valuation.ExerciseType::European,
    "not an European Option",
  )
  let payoff = match arguments.payoff {
    Some(payoff) => @instruments.as_striked_type_payoff(payoff)
    None => None
  }
  @base.ql_require(payoff is Some(_), "non-striked payoff given")
  let payoff = payoff.unwrap()
  let expiry = @valuation.Exercise::last_date(exercise)
  let dividend_discount = self.process.dividend_yield().get().discount(expiry)
  let risk_free = self.process.risk_free_rate().get()
  let risk_free_discount = risk_free.discount(expiry)
  let time = @curvebase.TermStructure::time_from_reference(risk_free, expiry)
  let spot = @processes.StochasticProcess1D::x0(self.process)
  let sigma = self.process.sigma()
  let nu = self.process.nu()
  let theta = self.process.theta()
  let omega = @core_math.ln(1.0 - theta * nu - sigma * sigma * nu / 2.0) / nu
  let shape = time / nu
  let gamma_denom = @core_math.exp(
      @distributions.GammaFunction::new().log_value(shape),
    ) *
    @core_math.pow(nu, shape)
  fn integrand(x : Double) -> Double raise {
    let adjusted_spot = spot *
      @core_math.exp(theta * x + omega * time + sigma * sigma * x / 2.0)
    let std_dev = sigma * (x / time).sqrt() * time.sqrt()
    let black = @formulas.BlackScholesCalculator::from_payoff(
      payoff, adjusted_spot, dividend_discount, std_dev, risk_free_discount,
    )
    let gamma_density = @core_math.pow(x, shape - 1.0) *
      @core_math.exp(-x / nu) /
      gamma_denom
    black.value() * gamma_density
  }
  let mut upper = 15.0 * (nu * time).sqrt()
  let target = self.absolute_error * 1.0e-4
  let mut tail_value = integrand(upper)
  while tail_value.abs() > target {
    upper *= 1.5
    tail_value = integrand(upper)
  }
  // Split the integration because the gamma density can be singular at zero.
  let split = 0.1
  let kronrod = @integrals.GaussKronrodNonAdaptive::new(
    self.absolute_error,
    1000,
    0.0,
  )
  let near_zero = @integrals.Integrator::call(kronrod, integrand, 0.0, split)
  let lobatto = @integrals.GaussLobattoIntegral::new(2000, self.absolute_error)
  let tail = @integrals.Integrator::call(lobatto, integrand, split, upper)
  let results = self.engine.get_results().instrument_results
  results.set_values(
    value=near_zero + tail,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
}

///|
pub impl @observe.Observable for VarianceGammaEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @instruments.OneAssetOptionEngine for VarianceGammaEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for VarianceGammaEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for VarianceGammaEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for VarianceGammaEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
