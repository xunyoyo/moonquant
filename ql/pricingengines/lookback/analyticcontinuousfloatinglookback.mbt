// Ported from QuantLib v1.44 ql/pricingengines/lookback/analyticcontinuousfloatinglookback.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/lookback/analyticcontinuousfloatinglookback.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Warren Chou
// Copyright (C) 2007 StatPro Italia srl

///|
pub struct AnalyticContinuousFloatingLookbackEngine {
  priv engine : @valuation.GenericEngine[
    @options.ContinuousFloatingLookbackOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticContinuousFloatingLookbackEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> AnalyticContinuousFloatingLookbackEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.ContinuousFloatingLookbackOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
pub fn AnalyticContinuousFloatingLookbackEngine::calculate(
  self : AnalyticContinuousFloatingLookbackEngine,
) -> Unit raise {
  let a = @valuation.GenericEngine::get_arguments(self.engine)
  let payoff = match a.payoff {
    Some(payoff) => @valuation.Payoff::floating_option_type(payoff)
    None => None
  }
  let option_type = match payoff {
    Some(option_type) => option_type
    None => @base.ql_fail("Non-floating payoff given")
  }
  let spot = @processes.StochasticProcess1D::x0(self.process)
  @base.ql_require(spot > 0.0, "negative or null underlying")
  let eta = match option_type {
    Call => 1.0
    Put => -1.0
  }
  let minmax = a.minmax.unwrap_or(0.0)
  let t = @processes.StochasticProcess1D::time(
    self.process,
    @valuation.Exercise::last_date(a.exercise.unwrap()),
  )
  let vol = @equityfx.BlackVolTermStructure::black_vol_time(
    self.process.black_volatility().get(),
    t,
    minmax,
  )
  let r = @yield.YieldTermStructure::zero_rate(
    self.process.risk_free_rate().get(),
    t,
    @curvebase.Continuous,
  ).rate()
  let q = @yield.YieldTermStructure::zero_rate(
    self.process.dividend_yield().get(),
    t,
    @curvebase.Continuous,
  ).rate()
  let dr = @yield.YieldTermStructure::discount_time(
    self.process.risk_free_rate().get(),
    t,
  )
  let dq = @yield.YieldTermStructure::discount_time(
    self.process.dividend_yield().get(),
    t,
  )
  let dev = vol * t.sqrt()
  let lambda = 2.0 * (r - q) / (vol * vol)
  let s = spot / minmax
  let d1 = @core_math.ln(s) / dev + 0.5 * (lambda + 1.0) * dev
  let n = @distributions.CumulativeNormalDistribution::new()
  let n1 = n.evaluate(eta * d1)
  let n2 = n.evaluate(eta * (d1 - dev))
  let n3 = n.evaluate(eta * (-d1 + lambda * dev))
  let n4 = n.evaluate(-eta * d1)
  let value = eta *
    (
      spot * dq * n1 -
      minmax * dr * n2 +
      spot * dr * (@core_math.pow(s, -lambda) * n3 - dq * n4 / dr) / lambda
    )
  @valuation.GenericEngine::get_results(self.engine).instrument_results.set_values(
    value~,
  )
}

///|
pub impl @observe.Observable for AnalyticContinuousFloatingLookbackEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticContinuousFloatingLookbackEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticContinuousFloatingLookbackEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|

///|
pub impl @options.ContinuousFloatingLookbackOptionEngine for AnalyticContinuousFloatingLookbackEngine with fn core(
  self,
) {
  self.engine
}
