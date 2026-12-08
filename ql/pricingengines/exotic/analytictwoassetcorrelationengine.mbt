// Ported from QuantLib v1.44 ql/pricingengines/exotic/analytictwoassetcorrelationengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/exotic/analytictwoassetcorrelationengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct AnalyticTwoAssetCorrelationEngine {
  priv engine : @valuation.GenericEngine[
    @options.TwoAssetCorrelationOptionArguments,
    @instruments.MultiAssetOptionResults,
  ]
  priv process1 : @equity.GeneralizedBlackScholesProcess
  priv process2 : @equity.GeneralizedBlackScholesProcess
  priv correlation : @observe.Handle[&@quotes.Quote]
}

///|
pub fn AnalyticTwoAssetCorrelationEngine::new(
  process1 : @equity.GeneralizedBlackScholesProcess,
  process2 : @equity.GeneralizedBlackScholesProcess,
  correlation : @observe.Handle[&@quotes.Quote],
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.TwoAssetCorrelationOptionArguments::new(),
    @instruments.MultiAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process1),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process2),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(correlation),
  )
  { engine, process1, process2, correlation, }
}

///|
pub impl @observe.Observable for AnalyticTwoAssetCorrelationEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticTwoAssetCorrelationEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticTwoAssetCorrelationEngine with fn calculate(
  self,
) raise {
  let args = self.engine.get_arguments()
  let exercise = match args.exercise {
    Some(e) => e
    None => @base.ql_fail("no exercise given")
  }
  let payoff = match args.payoff {
    Some(p) =>
      match @instruments.as_plain_vanilla_payoff(p) {
        Some(v) => v
        None => @base.ql_fail("non-plain payoff given")
      }
    None => @base.ql_fail("no payoff given")
  }
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  @base.ql_require(strike > 0.0, "strike must be positive")
  let expiry = @valuation.Exercise::last_date(exercise)
  let t = @processes.StochasticProcess1D::time(self.process2, expiry)
  let s1 = @quotes.Quote::value(self.process1.state_variable().get())
  let s2 = @quotes.Quote::value(self.process2.state_variable().get())
  @base.ql_require(s1 > 0.0, "negative or null underlying given")
  let t1 = @processes.StochasticProcess1D::time(self.process1, expiry)
  let t2 = @processes.StochasticProcess1D::time(self.process2, expiry)
  let vol1 = @equityfx.BlackVolTermStructure::black_vol_time(
    self.process1.black_volatility().get(),
    t1,
    strike,
  )
  let vol2 = @equityfx.BlackVolTermStructure::black_vol_time(
    self.process2.black_volatility().get(),
    t2,
    strike,
  )
  let q1 = @yield.YieldTermStructure::zero_rate(
    self.process1.dividend_yield().get(),
    t,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let q2 = @yield.YieldTermStructure::zero_rate(
    self.process2.dividend_yield().get(),
    t,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let r = @yield.YieldTermStructure::zero_rate(
    self.process1.risk_free_rate().get(),
    t,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let b1 = r - q1
  let b2 = r - q2
  let rho = @quotes.Quote::value(self.correlation.get())
  let x2 = args.strike2.unwrap_or(0.0)
  let y1 = (@math.ln(s1 / strike) + (b1 - vol1 * vol1 / 2.0) * t) /
    (vol1 * t.sqrt())
  let y2 = (@math.ln(s2 / x2) + (b2 - vol2 * vol2 / 2.0) * t) /
    (vol2 * t.sqrt())
  let m = @integrals.BivariateCumulativeNormalDistributionDr78::new(rho)
  let value = match @instruments.TypePayoff::option_type(payoff) {
    @valuation.Call =>
      s2 *
      @math.exp((b2 - r) * t) *
      m.call(y2 + vol2 * t.sqrt(), y1 + rho * vol2 * t.sqrt()) -
      x2 * @math.exp(-r * t) * m.call(y2, y1)
    @valuation.Put =>
      x2 * @math.exp(-r * t) * m.call(-y2, -y1) -
      s2 *
      @math.exp((b2 - r) * t) *
      m.call(-y2 - vol2 * t.sqrt(), -y1 - rho * vol2 * t.sqrt())
  }
  self.engine.get_results().instrument_results.set_values(value~)
}

///|
pub impl @options.TwoAssetCorrelationOptionEngine for AnalyticTwoAssetCorrelationEngine with fn core(
  self,
) {
  self.engine
}
