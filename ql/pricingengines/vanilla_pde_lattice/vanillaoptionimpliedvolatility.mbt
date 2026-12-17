// Ported from QuantLib v1.44 ql/instruments/vanillaoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2003, 2004, 2005, 2007 StatPro Italia srl

///|
/// Returns the implied volatility of a vanilla option without discrete dividends.
pub fn vanilla_option_implied_volatility(
  option : @options.VanillaOption,
  target_value : Double,
  process : @equity.GeneralizedBlackScholesProcess,
  accuracy~ : Double = 1.0e-4,
  max_evaluations~ : Int32 = 100,
  min_vol~ : Double = 1.0e-7,
  max_vol~ : Double = 4.0,
) -> Double raise {
  vanilla_option_implied_volatility_with_dividends(
    option,
    target_value,
    process,
    [],
    accuracy~,
    max_evaluations~,
    min_vol~,
    max_vol~,
  )
}

///|
/// Returns the implied volatility of a vanilla option with a dividend schedule.
pub fn vanilla_option_implied_volatility_with_dividends(
  option : @options.VanillaOption,
  target_value : Double,
  process : @equity.GeneralizedBlackScholesProcess,
  dividends : Array[&@core.Dividend],
  accuracy~ : Double = 1.0e-4,
  max_evaluations~ : Int32 = 100,
  min_vol~ : Double = 1.0e-7,
  max_vol~ : Double = 4.0,
) -> Double raise {
  @base.ql_require(!@valuation.Instrument::is_expired(option), "option expired")
  let vol_quote = @quotes.SimpleQuote::new(None)
  let new_process = @implied_vol.ImpliedVolatilityHelper::clone(
    process, vol_quote,
  )
  let exercise = @valuation.OptionInstrument::exercise(option)
  let engine : &@instruments.OneAssetOptionEngine = match
    @valuation.Exercise::type_(exercise) {
    European =>
      if dividends.is_empty() {
        @vanilla_analytic.AnalyticEuropeanEngine::new(new_process)
        as &@instruments.OneAssetOptionEngine
      } else {
        @vanilla_analytic.AnalyticDividendEuropeanEngine::new(
          new_process, dividends,
        )
        as &@instruments.OneAssetOptionEngine
      }
    American | Bermudan =>
      if dividends.is_empty() {
        FdBlackScholesVanillaEngine::new(new_process)
        as &@instruments.OneAssetOptionEngine
      } else {
        FdBlackScholesVanillaEngine::with_dividends(new_process, dividends)
        as &@instruments.OneAssetOptionEngine
      }
    _ => @base.ql_fail("unknown exercise type")
  }
  let binding = @valuation.EngineBinding::new(
    engine,
    @instruments.OneAssetOptionEngine::core(engine),
    fn(arguments) {
      @valuation.OptionInstrument::setup_arguments(option, arguments)
    },
    fn(_results) { () },
  )
  @implied_vol.ImpliedVolatilityHelper::calculate(
    binding, vol_quote, target_value, accuracy, max_evaluations, min_vol, max_vol,
  )
}
