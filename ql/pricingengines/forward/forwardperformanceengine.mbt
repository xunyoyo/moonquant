// Ported from QuantLib v1.44 ql/pricingengines/forward/forwardperformanceengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
/// Prices a strike-resetting option in units of its underlying.
pub struct ForwardPerformanceVanillaEngine {
  priv base : ForwardVanillaEngine
}

///|
pub fn ForwardPerformanceVanillaEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  make_original_engine~ : (@equity.GeneralizedBlackScholesProcess) -> &@instruments.OneAssetOptionEngine raise,
) -> Self raise @base.QlError {
  { base: ForwardVanillaEngine::new(process, make_original_engine~), }
}

///|
pub fn ForwardPerformanceVanillaEngine::calculate(self : Self) -> Unit raise {
  let original = self.base.calculate_original()
  self.get_original_results(original)
}

///|
/// Transfers the original engine's results. Protected in QuantLib.
pub fn ForwardPerformanceVanillaEngine::get_original_results(
  self : Self,
  original : @instruments.OneAssetOptionResults,
) -> Unit raise @base.QlError {
  let arguments = self.base.core.get_arguments()
  let results = self.base.core.get_results()
  let reset_date = arguments.reset_date.unwrap()
  let risk_free = self.base.process.risk_free_rate().get()
  let day_counter = @curvebase.TermStructure::day_counter(risk_free)
  let reset_time = day_counter.year_fraction(
    @curvebase.TermStructure::reference_date(risk_free),
    reset_date,
  )
  let discount = risk_free.discount(reset_date) /
    self.base.process.state_variable().get().value()
  let original_greeks = original.greeks
  let value = discount *
    original.instrument_results.value.unwrap_or(@base.null())
  results.instrument_results.set_values(value~)
  results.greeks.set_delta(Some(0.0))
  results.greeks.set_gamma(Some(0.0))
  let rate = risk_free
    .zero_rate_date(
      reset_date,
      day_counter,
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
    )
    .rate()
  results.greeks.set_theta(Some(rate * value))
  results.greeks.set_vega(
    Some(discount * original_greeks.vega.unwrap_or(@base.null())),
  )
  results.greeks.set_rho(
    Some(
      -reset_time * value +
      discount * original_greeks.rho.unwrap_or(@base.null()),
    ),
  )
  results.greeks.set_dividend_rho(
    Some(discount * original_greeks.dividend_rho.unwrap_or(@base.null())),
  )
}

///|
pub impl @observe.Observable for ForwardPerformanceVanillaEngine with fn node(
  self,
) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for ForwardPerformanceVanillaEngine with fn reset(
  self,
) {
  self.base.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for ForwardPerformanceVanillaEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.ForwardVanillaOptionEngine for ForwardPerformanceVanillaEngine with fn core(
  self,
) {
  self.base.core
}
