// Ported from QuantLib v1.44 ql/pricingengines/cliquet/analyticperformanceengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/cliquet/analyticperformanceengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2007 StatPro Italia srl

///|
pub struct AnalyticPerformanceEngine {
  priv engine : @valuation.GenericEngine[
    @options.CliquetOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticPerformanceEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> AnalyticPerformanceEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.CliquetOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
pub fn AnalyticPerformanceEngine::calculate(
  self : AnalyticPerformanceEngine,
) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let results = self.engine.get_results()
  @base.ql_require(
    arguments.accrued_coupon is None && arguments.last_fixing is None,
    "this engine cannot price options already started",
  )
  @base.ql_require(
    arguments.local_cap is None &&
    arguments.local_floor is None &&
    arguments.global_cap is None &&
    arguments.global_floor is None,
    "this engine cannot price capped/floored options",
  )
  let exercise = arguments.exercise.unwrap()
  @base.ql_require(exercise.type_() == European, "not an European option")
  let payoff = arguments.payoff.unwrap()
  let underlying = self.process.state_variable().get().value()
  @base.ql_require(underlying > 0.0, "negative or null underlying")
  let moneyness = @instruments.StrikedTypePayoff::strike(payoff)
  let plain = @instruments.PlainVanillaPayoff::new(
    @instruments.TypePayoff::option_type(payoff),
    1.0,
  )
  let reset_dates = arguments.reset_dates.copy()
  reset_dates.push(exercise.last_date())
  let risk_free = self.process.risk_free_rate().get()
  let dividends = self.process.dividend_yield().get()
  let volatility = self.process.black_volatility().get()
  let mut value = 0.0
  let mut theta = 0.0
  let mut rho = 0.0
  let mut dividend_rho = 0.0
  let mut vega = 0.0
  for i in 1..<reset_dates.length() {
    let start = reset_dates[i - 1]
    let end = reset_dates[i]
    let discount = risk_free.discount(start)
    let r_discount = risk_free.discount(end) / risk_free.discount(start)
    let q_discount = dividends.discount(end) / dividends.discount(start)
    let forward = 1.0 / moneyness * q_discount / r_discount
    let variance = volatility.black_forward_variance(
      start,
      end,
      underlying * moneyness,
    )
    let black = @formulas.BlackCalculator::from_payoff(
      plain,
      forward,
      variance.sqrt(),
      discount=r_discount,
    )
    let rf_dc = @curvebase.TermStructure::day_counter(risk_free)
    let div_dc = @curvebase.TermStructure::day_counter(dividends)
    let vol_dc = @curvebase.TermStructure::day_counter(volatility)
    let weighted_value = discount * moneyness * black.value()
    value += weighted_value
    theta += risk_free
      .forward_rate_dates(
        start,
        end,
        rf_dc,
        @curvebase.Continuous,
        frequency=@time.NoFrequency,
      )
      .rate() *
      weighted_value
    let dt = rf_dc.year_fraction(start, end)
    let t = rf_dc.year_fraction(
      @curvebase.TermStructure::reference_date(risk_free),
      start,
    )
    rho += discount * moneyness * (black.rho(dt) - t * black.value())
    let div_dt = div_dc.year_fraction(start, end)
    dividend_rho += discount * moneyness * black.dividend_rho(div_dt)
    let vol_dt = vol_dc.year_fraction(start, end)
    vega += discount * moneyness * black.vega(vol_dt)
  }
  results.instrument_results.set_values(value~)
  results.greeks.set_delta(Some(0.0))
  results.greeks.set_gamma(Some(0.0))
  results.greeks.set_theta(Some(theta))
  results.greeks.set_rho(Some(rho))
  results.greeks.set_dividend_rho(Some(dividend_rho))
  results.greeks.set_vega(Some(vega))
}

///|
pub impl @observe.Observable for AnalyticPerformanceEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticPerformanceEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticPerformanceEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.CliquetOptionEngine for AnalyticPerformanceEngine with fn core(
  self,
) {
  self.engine
}
