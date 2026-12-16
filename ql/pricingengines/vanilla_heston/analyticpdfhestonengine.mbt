// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticpdfhestonengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticpdfhestonengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Klaus Spanderen
// Copyright (C) 2014, 2015 Klaus Spanderen

///|
/// Analytic pricing engine for European payoffs under the Heston model.
pub struct AnalyticPDFHestonEngine {
  priv base : @framework.GenericModelEngine[
    @equity.HestonModel,
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv model : @equity.HestonModel
  priv integration_eps : Double
  priv max_integration_iterations : Int32
}

///|
pub fn AnalyticPDFHestonEngine::new(
  model : @equity.HestonModel,
  integration_eps~ : Double = 1.0e-6,
  max_integration_iterations~ : Int32 = 10000,
) -> Self raise @base.QlError {
  let base = @framework.GenericModelEngine::from_model(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
    model,
  )
  { base, model, integration_eps, max_integration_iterations, }
}

///|
/// Probability density in log-spot space, matching the C++ `Pv(x_t, t)` API.
pub fn AnalyticPDFHestonEngine::pv(
  self : Self,
  x_t : Double,
  t : Double,
) -> Double raise {
  @fdm_models.HestonRNDCalculator::new(
    self.model.process(),
    integration_eps=self.integration_eps,
    max_integration_iterations=self.max_integration_iterations,
  ).pdf(x_t, t)
}

///|
/// Cumulative probability up to the supplied spot level.
pub fn AnalyticPDFHestonEngine::cdf(
  self : Self,
  spot : Double,
  t : Double,
) -> Double raise {
  @fdm_models.HestonRNDCalculator::new(
    self.model.process(),
    integration_eps=self.integration_eps,
    max_integration_iterations=self.max_integration_iterations,
  ).cdf(@core_math.ln(spot), t)
}

///|
fn AnalyticPDFHestonEngine::weighted_payoff(
  self : Self,
  x_t : Double,
  t : Double,
  payoff : &@valuation.Payoff,
) -> Double raise {
  let risk_free = self.model.process().risk_free_rate().get()
  let discount = @yield.YieldTermStructure::discount_time(risk_free, t)
  let value = @valuation.Payoff::evaluate(payoff, @core_math.exp(x_t))
  if value != 0.0 {
    value * self.pv(x_t, t) * discount
  } else {
    0.0
  }
}

///|
pub fn AnalyticPDFHestonEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.base.get_arguments()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not an European option",
  )
  let payoff = match arguments.payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("null payoff given")
  }
  let process = self.model.process()
  let maturity_date = exercise.last_date()
  let t = @processes.StochasticProcess::time(process, maturity_date)
  let variance = process.theta() * t +
    (process.v0() - process.theta()) *
    (1.0 - @core_math.exp(-process.kappa() * t)) /
    process.kappa()
  let x_max = 8.0 * variance.sqrt()
  let x0 = @core_math.ln(process.s0().get().value())
  let risk_free = @yield.YieldTermStructure::discount_time(
    process.risk_free_rate().get(),
    t,
  )
  let dividend = @yield.YieldTermStructure::discount_time(
    process.dividend_yield().get(),
    t,
  )
  let drift = x0 + @core_math.ln(risk_free / dividend)
  let integrator = @integrals.GaussLobattoIntegral::new(
    self.max_integration_iterations,
    self.integration_eps,
  )
  let value = @integrals.Integrator::call(
    integrator,
    x => self.weighted_payoff(x, t, payoff),
    -x_max + drift,
    x_max + drift,
  )
  self.base.get_results().instrument_results.set_values(value~)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticPDFHestonEngine with fn reset(
  self,
) {
  self.base.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticPDFHestonEngine with fn calculate(
  self,
) raise {
  AnalyticPDFHestonEngine::calculate(self)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticPDFHestonEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @instruments.OneAssetOptionEngine for AnalyticPDFHestonEngine with fn core(
  self,
) {
  self.base.engine()
}

///|
pub impl @observe.Observable for AnalyticPDFHestonEngine with fn node(self) {
  @observe.Observable::node(self.base)
}
