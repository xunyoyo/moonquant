// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticdigitalamericanengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticdigitalamericanengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Neil Firth
// Copyright (C) 2004 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
/// Analytic pricing engine for American vanilla options with digital payoff.
pub struct AnalyticDigitalAmericanEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
/// Analytic pricing engine for American knock-out options with digital payoff.
pub struct AnalyticDigitalAmericanKOEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
fn new_digital_engine(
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
/// Constructs the knock-in digital American pricing engine.
pub fn AnalyticDigitalAmericanEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> AnalyticDigitalAmericanEngine raise @base.QlError {
  { engine: new_digital_engine(process), process, }
}

///|
/// Constructs the knock-out digital American pricing engine.
pub fn AnalyticDigitalAmericanKOEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> AnalyticDigitalAmericanKOEngine raise @base.QlError {
  { engine: new_digital_engine(process), process, }
}

///|
/// Returns whether the digital payoff is knock-in.
pub fn AnalyticDigitalAmericanEngine::knock_in(
  _self : AnalyticDigitalAmericanEngine,
) -> Bool {
  true
}

///|
/// Returns whether the digital payoff is knock-in.
pub fn AnalyticDigitalAmericanKOEngine::knock_in(
  _self : AnalyticDigitalAmericanKOEngine,
) -> Bool {
  false
}

///|
fn calculate_digital_american(
  engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ],
  process : @equity.GeneralizedBlackScholesProcess,
  knock_in : Bool,
) -> Unit raise {
  let arguments = engine.get_arguments()
  let exercise = match arguments.exercise {
    Some(exercise) =>
      match exercise.as_american_exercise() {
        Some(american) => american
        None => @base.ql_fail("non-American exercise given")
      }
    None => @base.ql_fail("non-American exercise given")
  }
  let volatility = process.black_volatility().get()
  @base.ql_require(
    @valuation.Exercise::date(exercise, 0) <=
    @curvebase.TermStructure::reference_date(volatility),
    "American option with window exercise not handled yet",
  )
  let payoff = match arguments.payoff {
    Some(payoff) =>
      match @instruments.as_striked_type_payoff(payoff) {
        Some(payoff) => payoff
        None => @base.ql_fail("non-striked payoff given")
      }
    None => @base.ql_fail("no payoff given")
  }
  let spot = @quotes.Quote::value(process.state_variable().get())
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let expiry = @valuation.Exercise::last_date(exercise)
  let variance = @equityfx.BlackVolTermStructure::black_variance(
    volatility,
    expiry,
    payoff.strike(),
  )
  let dividend_discount = @yield.YieldTermStructure::discount(
    process.dividend_yield().get(),
    expiry,
  )
  let risk_free_discount = @yield.YieldTermStructure::discount(
    process.risk_free_rate().get(),
    expiry,
  )
  let results = engine.get_results()
  if @valuation.EarlyExercise::payoff_at_expiry(exercise) {
    let pricer = @formulas.AmericanPayoffAtExpiry::new(
      spot,
      risk_free_discount,
      dividend_discount,
      variance,
      payoff,
      knock_in~,
    )
    results.instrument_results.set_values(value=pricer.value())
  } else {
    let pricer = @formulas.AmericanPayoffAtHit::new(
      spot, risk_free_discount, dividend_discount, variance, payoff,
    )
    results.instrument_results.set_values(value=pricer.value())
    results.greeks.set_delta(Some(pricer.delta()))
    results.greeks.set_gamma(Some(pricer.gamma()))
    let risk_free = process.risk_free_rate().get()
    let time = @curvebase.TermStructure::day_counter(risk_free).year_fraction(
      @curvebase.TermStructure::reference_date(risk_free),
      expiry,
    )
    results.greeks.set_rho(Some(pricer.rho(time)))
  }
}

///|
pub impl @observe.Observable for AnalyticDigitalAmericanEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @observe.Observable for AnalyticDigitalAmericanKOEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDigitalAmericanEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDigitalAmericanEngine with fn calculate(
  self,
) raise {
  calculate_digital_american(self.engine, self.process, self.knock_in())
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDigitalAmericanKOEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDigitalAmericanKOEngine with fn calculate(
  self,
) raise {
  calculate_digital_american(self.engine, self.process, self.knock_in())
}

///|
pub impl @instruments.OneAssetOptionEngine for AnalyticDigitalAmericanEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDigitalAmericanEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @instruments.OneAssetOptionEngine for AnalyticDigitalAmericanKOEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticDigitalAmericanKOEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
