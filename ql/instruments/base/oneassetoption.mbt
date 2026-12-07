// Ported from QuantLib v1.44 ql/instruments/oneassetoption.hpp.
// Ported from QuantLib v1.44 ql/instruments/oneassetoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
let one_asset_engine_slot : Ref[&OneAssetOptionEngine?] = Ref(None)

///|
/// Publishes an engine for the approved cross-package C++ dynamic cast (K0056).
pub fn publish_one_asset_option_engine(engine : &OneAssetOptionEngine) -> Unit {
  one_asset_engine_slot.val = Some(engine)
}

///|
/// Converts an erased pricing engine to the one-asset option engine family.
pub fn as_one_asset_option_engine(
  engine : &@valuation.AbstractPricingEngine,
) -> &OneAssetOptionEngine? {
  one_asset_engine_slot.val = None
  @valuation.AbstractPricingEngine::publish_self(engine)
  let result = one_asset_engine_slot.val
  one_asset_engine_slot.val = None
  result
}

///|
/// Greeks returned by a single-asset option pricing engine.
pub struct OneAssetOptionResults {
  instrument_results : @valuation.InstrumentResults
  greeks : @valuation.Greeks
  more_greeks : @valuation.MoreGreeks
}

///|
pub fn OneAssetOptionResults::new() -> OneAssetOptionResults {
  {
    instrument_results: @valuation.InstrumentResults::new(),
    greeks: @valuation.Greeks::new(),
    more_greeks: @valuation.MoreGreeks::new(),
  }
}

///|
pub impl @valuation.PricingEngineResults for OneAssetOptionResults with fn reset(
  self,
) {
  @valuation.PricingEngineResults::reset(self.greeks)
  @valuation.PricingEngineResults::reset(self.more_greeks)
  @valuation.PricingEngineResults::reset(self.instrument_results)
}

///|
pub impl @valuation.InstrumentEngineResults for OneAssetOptionResults with fn instrument_results(
  self,
) {
  self.instrument_results
}

///|
/// State for an option on one asset. Greek result fields begin as missing,
/// matching QuantLib's `Null<Real>` initialization.
pub struct OneAssetOption {
  option_base : @valuation.OptionBase
  mut delta_value : Double?
  mut delta_forward_value : Double?
  mut elasticity_value : Double?
  mut gamma_value : Double?
  mut theta_value : Double?
  mut theta_per_day_value : Double?
  mut vega_value : Double?
  mut rho_value : Double?
  mut dividend_rho_value : Double?
  mut strike_sensitivity_value : Double?
  mut itm_cash_probability_value : Double?
}

///|
pub fn OneAssetOption::new(
  payoff : &@valuation.Payoff,
  exercise : &@valuation.Exercise,
) -> OneAssetOption raise @base.QlError {
  let option_base = @valuation.OptionBase::new(payoff, exercise)
  {
    option_base,
    delta_value: None,
    delta_forward_value: None,
    elasticity_value: None,
    gamma_value: None,
    theta_value: None,
    theta_per_day_value: None,
    vega_value: None,
    rho_value: None,
    dividend_rho_value: None,
    strike_sensitivity_value: None,
    itm_cash_probability_value: None,
  }
}

///|
/// Family of pricing engines accepted by a one-asset option, checked at compile time (K0035).
pub(open) trait OneAssetOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    @valuation.OptionArguments,
    OneAssetOptionResults,
  ]
}

///|
pub fn OneAssetOption::set_pricing_engine(
  self : OneAssetOption,
  engine : &OneAssetOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    OneAssetOptionEngine::core(engine),
    fn(arguments) { self.option_base.setup_arguments(arguments) },
    fn(results) { self.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub impl @observe.Observable for OneAssetOption with fn node(self) {
  @valuation.InstrumentBase::node(self.option_base.instrument_base())
}

///|
pub impl @valuation.Instrument for OneAssetOption with fn base(self) {
  self.option_base.instrument_base()
}

///|
pub impl @valuation.OptionInstrument for OneAssetOption with fn option_base(
  self,
) {
  self.option_base
}

///|
pub impl @valuation.Instrument for OneAssetOption with fn is_expired(self) raise {
  let event = @observe.SimpleEvent::new(
    @valuation.Exercise::last_date(self.option_base.exercise()),
  )
  @observe.Event::has_occurred(event)
}

///|
pub impl @valuation.Instrument for OneAssetOption with fn setup_expired(self) raise {
  self.option_base
  .instrument_base()
  .set_results(@valuation.InstrumentResults::new(value=0.0, error_estimate=0.0))
  self.delta_value = Some(0.0)
  self.delta_forward_value = Some(0.0)
  self.elasticity_value = Some(0.0)
  self.gamma_value = Some(0.0)
  self.theta_value = Some(0.0)
  self.theta_per_day_value = Some(0.0)
  self.vega_value = Some(0.0)
  self.rho_value = Some(0.0)
  self.dividend_rho_value = Some(0.0)
  self.strike_sensitivity_value = Some(0.0)
  self.itm_cash_probability_value = Some(0.0)
}

///|
/// Copy the common and extended Greeks from pricing-engine results.
pub fn OneAssetOption::fetch_results(
  self : OneAssetOption,
  results : OneAssetOptionResults,
) -> Unit {
  self.option_base.instrument_base().set_results(results.instrument_results)
  self.delta_value = results.greeks.delta
  self.gamma_value = results.greeks.gamma
  self.theta_value = results.greeks.theta
  self.vega_value = results.greeks.vega
  self.rho_value = results.greeks.rho
  self.dividend_rho_value = results.greeks.dividend_rho
  self.delta_forward_value = results.more_greeks.delta_forward
  self.elasticity_value = results.more_greeks.elasticity
  self.theta_per_day_value = results.more_greeks.theta_per_day
  self.strike_sensitivity_value = results.more_greeks.strike_sensitivity
  self.itm_cash_probability_value = results.more_greeks.itm_cash_probability
}

///|
fn require_greek(value : Double?, name : String) -> Double raise @base.QlError {
  @base.ql_require(value is Some(_), name + " not provided")
  value.unwrap()
}

///|
pub fn OneAssetOption::delta(self : OneAssetOption) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_greek(self.delta_value, "delta")
}

///|
pub fn OneAssetOption::delta_forward(self : OneAssetOption) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_greek(self.delta_forward_value, "forward delta")
}

///|
pub fn OneAssetOption::elasticity(self : OneAssetOption) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_greek(self.elasticity_value, "elasticity")
}

///|
pub fn OneAssetOption::gamma(self : OneAssetOption) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_greek(self.gamma_value, "gamma")
}

///|
pub fn OneAssetOption::theta(self : OneAssetOption) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_greek(self.theta_value, "theta")
}

///|
pub fn OneAssetOption::theta_per_day(self : OneAssetOption) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_greek(self.theta_per_day_value, "theta per-day")
}

///|
pub fn OneAssetOption::vega(self : OneAssetOption) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_greek(self.vega_value, "vega")
}

///|
pub fn OneAssetOption::rho(self : OneAssetOption) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_greek(self.rho_value, "rho")
}

///|
pub fn OneAssetOption::dividend_rho(self : OneAssetOption) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_greek(self.dividend_rho_value, "dividend rho")
}

///|
pub fn OneAssetOption::strike_sensitivity(
  self : OneAssetOption,
) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_greek(self.strike_sensitivity_value, "strike sensitivity")
}

///|
pub fn OneAssetOption::itm_cash_probability(
  self : OneAssetOption,
) -> Double raise {
  @valuation.Instrument::calculate(self)
  require_greek(
    self.itm_cash_probability_value,
    "in-the-money cash probability",
  )
}
