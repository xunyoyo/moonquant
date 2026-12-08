// Ported from QuantLib v1.44 ql/pricingengines/asian/analytic_cont_geom_av_price.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/asian/analytic_cont_geom_av_price.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
pub struct AnalyticContinuousGeometricAveragePriceAsianEngine {
  priv engine : @valuation.GenericEngine[
    @options.ContinuousAveragingAsianOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticContinuousGeometricAveragePriceAsianEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> AnalyticContinuousGeometricAveragePriceAsianEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.ContinuousAveragingAsianOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
pub fn AnalyticContinuousGeometricAveragePriceAsianEngine::calculate(
  self : AnalyticContinuousGeometricAveragePriceAsianEngine,
) -> Unit raise {
  let arguments = @valuation.GenericEngine::get_arguments(self.engine)
  let results = @valuation.GenericEngine::get_results(self.engine)
  @base.ql_require(
    arguments.average_type == Some(@instruments.Geometric),
    "not a geometric average option",
  )
  let exercise = asian_exercise(arguments.exercise)
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not an European Option",
  )
  @base.ql_require(
    arguments.start_date is None ||
    arguments.start_date == Some(Default::default()),
    "seasoned continuous geometric Asian options not yet supported - requires adjustment of forward price and variance based on accumulated geometric average. This feature needs mathematical review and implementation.",
  )
  let expiry = exercise.last_date()
  let payoff = asian_plain_payoff(arguments.payoff)
  let vol = self.process.black_volatility().get()
  let risk_free = self.process.risk_free_rate().get()
  let dividend = self.process.dividend_yield().get()
  let volatility = vol.black_vol(expiry, payoff.strike())
  let variance = vol.black_variance(expiry, payoff.strike())
  let risk_free_discount = risk_free.discount(expiry)
  let rdc = @curvebase.TermStructure::day_counter(risk_free)
  let ddc = @curvebase.TermStructure::day_counter(dividend)
  let vdc = @curvebase.TermStructure::day_counter(vol)
  let rate = asian_continuous_rate(risk_free, expiry, rdc)
  let dividend_rate = asian_continuous_rate(dividend, expiry, ddc)
  let dividend_yield = 0.5 *
    (rate + dividend_rate + volatility * volatility / 6.0)
  let t_q = ddc.year_fraction(
    @curvebase.TermStructure::reference_date(dividend),
    expiry,
  )
  let dividend_discount = @math.exp(-dividend_yield * t_q)
  let spot = self.process.state_variable().get().value()
  @base.ql_require(spot > 0.0, "negative or null underlying")
  let forward = spot * dividend_discount / risk_free_discount
  let calculator = @formulas.BlackCalculator::from_payoff(
    payoff,
    forward,
    (variance / 3.0).sqrt(),
    discount=risk_free_discount,
  )
  results.instrument_results.set_values(value=calculator.value())
  results.greeks.set_delta(Some(calculator.delta(spot)))
  results.greeks.set_gamma(Some(calculator.gamma(spot)))
  let t_r = rdc.year_fraction(
    @curvebase.TermStructure::reference_date(risk_free),
    expiry,
  )
  results.greeks.set_dividend_rho(Some(calculator.dividend_rho(t_q) / 2.0))
  results.greeks.set_rho(
    Some(calculator.rho(t_r) + 0.5 * calculator.dividend_rho(t_q)),
  )
  let t_v = vdc.year_fraction(
    @curvebase.TermStructure::reference_date(vol),
    expiry,
  )
  results.greeks.set_vega(
    Some(
      calculator.vega(t_v) / 3.0.sqrt() +
      calculator.dividend_rho(t_q) * volatility / 6.0,
    ),
  )
  results.greeks.set_theta(Some(calculator.theta(spot, t_v))) catch {
    _ => results.greeks.set_theta(None)
  }
}

///|
pub impl @observe.Observable for AnalyticContinuousGeometricAveragePriceAsianEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticContinuousGeometricAveragePriceAsianEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticContinuousGeometricAveragePriceAsianEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.ContinuousAveragingAsianOptionEngine for AnalyticContinuousGeometricAveragePriceAsianEngine with fn core(
  self,
) {
  self.engine
}
