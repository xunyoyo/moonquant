// Ported from QuantLib v1.44 ql/instruments/multiassetoption.hpp.
// Ported from QuantLib v1.44 ql/instruments/multiassetoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Neil Firth
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2007 StatPro Italia srl

///|
/// Results returned by a multi-asset option pricing engine.
pub struct MultiAssetOptionResults {
  instrument_results : @valuation.InstrumentResults
  greeks : @valuation.Greeks
}

///|
pub fn MultiAssetOptionResults::new() -> MultiAssetOptionResults {
  {
    instrument_results: @valuation.InstrumentResults::new(),
    greeks: @valuation.Greeks::new(),
  }
}

///|
pub impl @valuation.PricingEngineResults for MultiAssetOptionResults with fn reset(
  self,
) {
  @valuation.PricingEngineResults::reset(self.greeks)
  @valuation.PricingEngineResults::reset(self.instrument_results)
}

///|
pub impl @valuation.InstrumentEngineResults for MultiAssetOptionResults with fn instrument_results(
  self,
) {
  self.instrument_results
}

///|
pub struct MultiAssetOption {
  option_base : @valuation.OptionBase
  mut prior_instrument_results : @valuation.InstrumentResults
  mut delta_value : Double?
  mut gamma_value : Double?
  mut theta_value : Double?
  mut vega_value : Double?
  mut rho_value : Double?
  mut dividend_rho_value : Double?
}

///|
pub fn MultiAssetOption::new(
  payoff : &@valuation.Payoff,
  exercise : &@valuation.Exercise,
) -> MultiAssetOption raise @base.QlError {
  let option_base = @valuation.OptionBase::new(payoff, exercise)
  {
    option_base,
    prior_instrument_results: @valuation.InstrumentResults::new(),
    delta_value: None,
    gamma_value: None,
    theta_value: None,
    vega_value: None,
    rho_value: None,
    dividend_rho_value: None,
  }
}

///|
/// Family of pricing engines accepted by a multi-asset option (K0035).
pub(open) trait MultiAssetOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    @valuation.OptionArguments,
    MultiAssetOptionResults,
  ]
}

///|
pub fn MultiAssetOption::set_pricing_engine(
  self : MultiAssetOption,
  engine : &MultiAssetOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    MultiAssetOptionEngine::core(engine),
    fn(arguments) { self.option_base.setup_arguments(arguments) },
    fn(results) { self.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub impl @observe.Observable for MultiAssetOption with fn node(self) {
  @valuation.InstrumentBase::node(self.option_base.instrument_base())
}

///|
pub impl @valuation.Instrument for MultiAssetOption with fn base(self) {
  self.option_base.instrument_base()
}

///|
pub impl @valuation.OptionInstrument for MultiAssetOption with fn option_base(
  self,
) {
  self.option_base
}

///|
pub impl @valuation.Instrument for MultiAssetOption with fn is_expired(self) raise {
  let event = @observe.SimpleEvent::new(
    @valuation.Exercise::last_date(self.option_base.exercise()),
  )
  @observe.Event::has_occurred(event)
}

///|
pub impl @valuation.Instrument for MultiAssetOption with fn setup_expired(self) raise {
  let previous = self.prior_instrument_results
  let expired_results = @valuation.InstrumentResults::new(
    additional_results=previous.additional_results.map(fn(_, value) {
      copy_additional_result(value)
    }),
  )
  match (previous.error_estimate, previous.valuation_date) {
    (Some(error_estimate), Some(valuation_date)) =>
      expired_results.set_values(value=0.0, error_estimate~, valuation_date~)
    (Some(error_estimate), None) =>
      expired_results.set_values(value=0.0, error_estimate~)
    (None, Some(valuation_date)) =>
      expired_results.set_values(value=0.0, valuation_date~)
    (None, None) => expired_results.set_values(value=0.0)
  }
  self.option_base.instrument_base().set_results(expired_results)
  self.delta_value = Some(0.0)
  self.gamma_value = Some(0.0)
  self.theta_value = Some(0.0)
  self.vega_value = Some(0.0)
  self.rho_value = Some(0.0)
  self.dividend_rho_value = Some(0.0)
}

///|
pub fn MultiAssetOption::setup_arguments(
  self : MultiAssetOption,
  arguments : @valuation.OptionArguments,
) -> Unit {
  self.option_base.setup_arguments(arguments)
}

///|
pub fn MultiAssetOption::fetch_results(
  self : MultiAssetOption,
  results : MultiAssetOptionResults,
) -> Unit {
  self.prior_instrument_results = copy_instrument_results(
    results.instrument_results,
  )
  self.option_base.instrument_base().set_results(self.prior_instrument_results)
  self.delta_value = results.greeks.delta
  self.gamma_value = results.greeks.gamma
  self.theta_value = results.greeks.theta
  self.vega_value = results.greeks.vega
  self.rho_value = results.greeks.rho
  self.dividend_rho_value = results.greeks.dividend_rho
}

///|
fn copy_instrument_results(
  results : @valuation.InstrumentResults,
) -> @valuation.InstrumentResults {
  let copied = @valuation.InstrumentResults::new(
    additional_results=results.additional_results.map(fn(_, value) {
      copy_additional_result(value)
    }),
  )
  match (results.value, results.error_estimate, results.valuation_date) {
    (Some(value), Some(error_estimate), Some(valuation_date)) =>
      copied.set_values(value~, error_estimate~, valuation_date~)
    (Some(value), Some(error_estimate), None) =>
      copied.set_values(value~, error_estimate~)
    (Some(value), None, Some(valuation_date)) =>
      copied.set_values(value~, valuation_date~)
    (Some(value), None, None) => copied.set_values(value~)
    (None, Some(error_estimate), Some(valuation_date)) =>
      copied.set_values(error_estimate~, valuation_date~)
    (None, Some(error_estimate), None) => copied.set_values(error_estimate~)
    (None, None, Some(valuation_date)) => copied.set_values(valuation_date~)
    (None, None, None) => ()
  }
  copied
}

///|
fn copy_additional_result(
  result : @valuation.AdditionalResult,
) -> @valuation.AdditionalResult {
  match result {
    Real(value) => Real(value)
    Text(value) => Text(value)
    Date(value) => Date(value)
    Vector(values) => Vector(values.copy())
  }
}

///|
pub fn MultiAssetOption::delta(self : MultiAssetOption) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_greek(self.delta_value, "delta")
}

///|
pub fn MultiAssetOption::gamma(self : MultiAssetOption) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_greek(self.gamma_value, "gamma")
}

///|
pub fn MultiAssetOption::theta(self : MultiAssetOption) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_greek(self.theta_value, "theta")
}

///|
pub fn MultiAssetOption::vega(self : MultiAssetOption) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_greek(self.vega_value, "vega")
}

///|
pub fn MultiAssetOption::rho(self : MultiAssetOption) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_greek(self.rho_value, "rho")
}

///|
pub fn MultiAssetOption::dividend_rho(self : MultiAssetOption) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_greek(self.dividend_rho_value, "dividend rho")
}
