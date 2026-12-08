// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticdividendeuropeanengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticdividendeuropeanengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2007 StatPro Italia srl

///|
/// Pricing engine for European options with discrete cash dividends.
pub struct AnalyticDividendEuropeanEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv dividends : @instruments.DividendSchedule
}

///|
pub fn AnalyticDividendEuropeanEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  dividends : @instruments.DividendSchedule,
) -> AnalyticDividendEuropeanEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, dividends, }
}

///|
pub fn AnalyticDividendEuropeanEngine::calculate(
  self : AnalyticDividendEuropeanEngine,
) -> Unit raise {
  let arguments = @valuation.GenericEngine::get_arguments(self.engine)
  let results = @valuation.GenericEngine::get_results(self.engine)
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
  @base.ql_require(exercise.type_() == European, "not an European option")
  let payoff = match arguments.payoff {
    Some(payoff) => @instruments.as_striked_type_payoff(payoff)
    None => None
  }
  let payoff = match payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("non-striked payoff given")
  }
  let expiry = exercise.last_date()
  let risk_free = self.process.risk_free_rate().get()
  let dividends_curve = self.process.dividend_yield().get()
  let volatility = self.process.black_volatility().get()
  let settlement = @curvebase.TermStructure::reference_date(risk_free)
  let mut riskless = 0.0
  for dividend in self.dividends {
    let cash_date = @observe.Event::date(dividend)
    if cash_date >= settlement && cash_date <= expiry {
      riskless += @core.CashFlow::amount(dividend) *
        risk_free.discount(cash_date) /
        dividends_curve.discount(cash_date)
    }
  }
  let spot = self.process.state_variable().get().value() - riskless
  @base.ql_require(
    spot > 0.0,
    "negative or null underlying after subtracting dividends",
  )
  let dividend_discount = dividends_curve.discount(expiry)
  let risk_free_discount = risk_free.discount(expiry)
  let variance = volatility.black_variance(expiry, payoff.strike())
  let calculator = @formulas.BlackScholesCalculator::from_payoff(
    payoff,
    spot,
    dividend_discount,
    variance.sqrt(),
    risk_free_discount,
  )
  results.instrument_results.set_values(value=calculator.value())
  results.greeks.set_delta(Some(calculator.delta()))
  results.greeks.set_gamma(Some(calculator.gamma()))
  let t_vol = @curvebase.TermStructure::time_from_reference(volatility, expiry)
  results.greeks.set_vega(Some(calculator.vega(t_vol)))
  let t_expiry = @processes.StochasticProcess1D::time(self.process, expiry)
  let mut delta_theta = 0.0
  let mut delta_rho = 0.0
  for dividend in self.dividends {
    let cash_date = @observe.Event::date(dividend)
    if cash_date >= settlement && cash_date <= expiry {
      let t = @processes.StochasticProcess1D::time(self.process, cash_date)
      delta_rho += @core.CashFlow::amount(dividend) *
        t *
        risk_free.discount_time(t) /
        dividends_curve.discount_time(t)
      let rate_diff = risk_free
        .zero_rate_date(
          cash_date,
          @curvebase.TermStructure::day_counter(risk_free),
          @curvebase.Continuous,
          frequency=@time.Annual,
        )
        .rate() -
        dividends_curve
        .zero_rate_date(
          cash_date,
          @curvebase.TermStructure::day_counter(dividends_curve),
          @curvebase.Continuous,
          frequency=@time.Annual,
        )
        .rate()
      delta_theta -= @core.CashFlow::amount(dividend) *
        rate_diff *
        risk_free.discount(cash_date) /
        dividends_curve.discount(cash_date)
    }
  }
  results.greeks.set_theta(
    Some(calculator.theta(t_expiry) + delta_theta * calculator.delta()),
  ) catch {
    _ => results.greeks.set_theta(None)
  }
  results.greeks.set_rho(
    Some(calculator.rho(t_expiry) + delta_rho * calculator.delta()),
  )
}

///|
pub impl @observe.Observable for AnalyticDividendEuropeanEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDividendEuropeanEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDividendEuropeanEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @instruments.OneAssetOptionEngine for AnalyticDividendEuropeanEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDividendEuropeanEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
