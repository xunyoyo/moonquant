// Ported from QuantLib v1.44 ql/pricingengines/vanilla/integralengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/integralengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
/// Integral pricing engine for European vanilla options.
pub struct IntegralEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn IntegralEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> IntegralEngine raise @base.QlError {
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
pub fn IntegralEngine::calculate(self : IntegralEngine) -> Unit raise {
  let arguments = @valuation.GenericEngine::get_arguments(self.engine)
  let results = @valuation.GenericEngine::get_results(self.engine)
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
  @base.ql_require(exercise.type_() == European, "not an European Option")
  let payoff = match arguments.payoff {
    Some(payoff) => @instruments.as_striked_type_payoff(payoff)
    None => None
  }
  let payoff = match payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("non-striked payoff given")
  }
  let expiry = exercise.last_date()
  let volatility = self.process.black_volatility().get()
  let dividends = self.process.dividend_yield().get()
  let risk_free = self.process.risk_free_rate().get()
  let variance = volatility.black_variance(expiry, payoff.strike())
  let dividend_discount = dividends.discount(expiry)
  let risk_free_discount = risk_free.discount(expiry)
  let drift = @math.ln(dividend_discount / risk_free_discount) - 0.5 * variance
  let spot = self.process.state_variable().get().value()
  let integrand = fn(x : Double) raise {
    let underlying = spot * @math.exp(x)
    @valuation.Payoff::evaluate(payoff, underlying) *
    @math.exp(-((x - drift) * (x - drift)) / (2.0 * variance))
  }
  let bound = 10.0 * variance.sqrt()
  let integral = @integrals.SegmentIntegral::new(5000)
  let integral_value = @integrals.Integrator::integrate(
    integral,
    integrand,
    drift - bound,
    drift + bound,
  )
  let value = risk_free_discount /
    (2.0 * @base.M_PI * variance).sqrt() *
    integral_value
  results.instrument_results.set_values(value~)
}

///|
pub impl @observe.Observable for IntegralEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for IntegralEngine with fn reset(self) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for IntegralEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @instruments.OneAssetOptionEngine for IntegralEngine with fn core(self) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for IntegralEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
