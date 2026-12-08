// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticeuropeanengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticeuropeanengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2007 StatPro Italia srl

///|
/// Pricing engine for European vanilla options using Black-Scholes formulae.
pub struct AnalyticEuropeanEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv discount_curve : &@yield.YieldTermStructure?
}

///|
pub fn AnalyticEuropeanEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> AnalyticEuropeanEngine raise @base.QlError {
  let engine = new_european_engine(process)
  { engine, process, discount_curve: None, }
}

///|
pub fn AnalyticEuropeanEngine::with_discount_curve(
  process : @equity.GeneralizedBlackScholesProcess,
  discount_curve : &@yield.YieldTermStructure,
) -> AnalyticEuropeanEngine raise @base.QlError {
  let engine = new_european_engine(process)
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(discount_curve),
  )
  { engine, process, discount_curve: Some(discount_curve), }
}

///|
fn new_european_engine(
  process : @equity.GeneralizedBlackScholesProcess,
) -> @valuation.GenericEngine[
  @valuation.OptionArguments,
  @instruments.OneAssetOptionResults,
] raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  engine
}

///|
pub fn AnalyticEuropeanEngine::calculate(
  self : AnalyticEuropeanEngine,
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
  let dividends = self.process.dividend_yield().get()
  let volatility = self.process.black_volatility().get()
  let discount_curve = match self.discount_curve {
    Some(curve) => curve
    None => risk_free
  }
  let variance = volatility.black_variance(expiry, payoff.strike())
  let dividend_discount = dividends.discount(expiry)
  let discount = discount_curve.discount(expiry)
  let risk_free_discount = risk_free.discount(expiry)
  let spot = self.process.state_variable().get().value()
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let growth = dividend_discount * discount / risk_free_discount
  let t_vol = @curvebase.TermStructure::time_from_reference(volatility, expiry)
  let calculator = @formulas.BlackScholesCalculator::from_payoff(
    payoff,
    spot,
    growth,
    variance.sqrt(),
    discount,
  )
  results.instrument_results.set_values(value=calculator.value())
  results.greeks.set_delta(Some(calculator.delta()))
  results.greeks.set_gamma(Some(calculator.gamma()))
  results.greeks.set_vega(Some(calculator.vega(t_vol)))
  results.more_greeks.set_delta_forward(Some(calculator.delta_forward()))
  results.more_greeks.set_elasticity(Some(calculator.elasticity()))
  results.more_greeks.set_strike_sensitivity(
    Some(calculator.strike_sensitivity()),
  )
  results.more_greeks.set_itm_cash_probability(
    Some(calculator.itm_cash_probability()),
  )
  let discount_day_counter = @curvebase.TermStructure::day_counter(
    discount_curve,
  )
  let t_risk = discount_day_counter.year_fraction(
    @curvebase.TermStructure::reference_date(risk_free),
    expiry,
  )
  let t_dividend = @curvebase.TermStructure::time_from_reference(
    dividends, expiry,
  )
  results.greeks.set_rho(Some(calculator.rho(t_risk)))
  results.greeks.set_dividend_rho(Some(calculator.dividend_rho(t_dividend)))
  try {
    results.greeks.set_theta(Some(calculator.theta(t_vol)))
    results.more_greeks.set_theta_per_day(Some(calculator.theta_per_day(t_vol)))
  } catch {
    _ => {
      results.greeks.set_theta(None)
      results.more_greeks.set_theta_per_day(None)
    }
  }
  let additional_results = results.instrument_results.additional_results
  additional_results.set("spot", @valuation.AdditionalResult::Real(spot))
  additional_results.set(
    "dividendDiscount",
    @valuation.AdditionalResult::Real(dividend_discount),
  )
  additional_results.set(
    "riskFreeDiscount",
    @valuation.AdditionalResult::Real(risk_free_discount),
  )
  additional_results.set(
    "forward",
    @valuation.AdditionalResult::Real(
      spot * dividend_discount / risk_free_discount,
    ),
  )
  additional_results.set(
    "strike",
    @valuation.AdditionalResult::Real(payoff.strike()),
  )
  additional_results.set(
    "volatility",
    @valuation.AdditionalResult::Real((variance / t_vol).sqrt()),
  )
  additional_results.set(
    "timeToExpiry",
    @valuation.AdditionalResult::Real(t_vol),
  )
}

///|
pub impl @observe.Observable for AnalyticEuropeanEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticEuropeanEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticEuropeanEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @instruments.OneAssetOptionEngine for AnalyticEuropeanEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticEuropeanEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
