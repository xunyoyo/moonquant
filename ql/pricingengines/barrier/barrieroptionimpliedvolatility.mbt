// Ported from QuantLib v1.44 ql/instruments/barrieroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Neil Firth
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
/// Returns the implied volatility of a European barrier option without discrete dividends.
pub fn barrier_option_implied_volatility(
  option : @options.BarrierOption,
  target_value : Double,
  process : @equity.GeneralizedBlackScholesProcess,
  accuracy~ : Double = 1.0e-4,
  max_evaluations~ : Int32 = 100,
  min_vol~ : Double = 1.0e-7,
  max_vol~ : Double = 4.0,
) -> Double raise {
  barrier_option_implied_volatility_with_dividends(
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
/// Returns the implied volatility of a European barrier option with a dividend schedule.
pub fn barrier_option_implied_volatility_with_dividends(
  option : @options.BarrierOption,
  target_value : Double,
  process : @equity.GeneralizedBlackScholesProcess,
  dividends : Array[&@cashflows.Dividend],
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
  let engine : &@options.BarrierOptionEngine = match
    @valuation.Exercise::type_(exercise) {
    European =>
      if dividends.is_empty() {
        AnalyticBarrierEngine::new(new_process) as &@options.BarrierOptionEngine
      } else {
        FdBlackScholesBarrierEngine::with_dividends(new_process, dividends)
        as &@options.BarrierOptionEngine
      }
    American | Bermudan =>
      @base.ql_fail("engine not available for non-European barrier option")
  }
  let binding = @valuation.EngineBinding::new(
    engine,
    @options.BarrierOptionEngine::core(engine),
    fn(arguments) { option.setup_arguments(arguments) },
    fn(_results) { () },
  )
  @implied_vol.ImpliedVolatilityHelper::calculate(
    binding, vol_quote, target_value, accuracy, max_evaluations, min_vol, max_vol,
  )
}
