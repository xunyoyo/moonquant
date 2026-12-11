// Ported from QuantLib v1.44 ql/experimental/mcbasket/pathmultiassetoption.hpp.
// Ported from QuantLib v1.44 ql/experimental/mcbasket/pathmultiassetoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andrea Odetti

///|
/// Shared state for subclasses implementing a multi-asset path option.
pub struct PathMultiAssetOptionBase {
  instrument : @valuation.InstrumentBase
}

///|
pub fn PathMultiAssetOptionBase::new() -> PathMultiAssetOptionBase raise @base.QlError {
  { instrument: @valuation.InstrumentBase::new(), }
}

///|
/// Stores results on the shared instrument state used by engine and direct
/// calculations.
pub fn PathMultiAssetOptionBase::set_results(
  self : PathMultiAssetOptionBase,
  results : @valuation.InstrumentResults,
) -> Unit {
  self.instrument.set_results(results)
}

///|
/// Common interface for path-dependent options on multiple assets.
/// Implement Instrument::is_expired and Instrument::setup_expired by
/// delegating to the corresponding path-option helpers for base behavior.
pub(open) trait PathMultiAssetOption: @valuation.Instrument {
  fn path_multi_asset_option_base(Self) -> PathMultiAssetOptionBase
  fn path_payoff(Self) -> &PathPayoff
  fn fixing_dates(Self) -> Array[@time.Date]
  fn setup_arguments(Self, PathMultiAssetOptionArguments) -> Unit = _
  fn is_path_option_expired(Self) -> Bool raise = _
  fn setup_expired_path_option(Self) -> Unit = _
}

///|
pub struct PathMultiAssetOptionArguments {
  mut payoff : &PathPayoff?
  mut fixing_dates : Array[@time.Date]
}

///|
pub fn PathMultiAssetOptionArguments::new() -> PathMultiAssetOptionArguments {
  { payoff: None, fixing_dates: [], }
}

///|
pub fn PathMultiAssetOptionArguments::set_payoff(
  self : PathMultiAssetOptionArguments,
  payoff : &PathPayoff?,
) -> Unit {
  self.payoff = payoff
}

///|
pub fn PathMultiAssetOptionArguments::set_fixing_dates(
  self : PathMultiAssetOptionArguments,
  fixing_dates : Array[@time.Date],
) -> Unit {
  self.fixing_dates = fixing_dates.copy()
}

///|
pub impl @valuation.PricingEngineArguments for PathMultiAssetOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(!self.fixing_dates.is_empty(), "no dates given")
}

///|
impl PathMultiAssetOption with fn setup_arguments(self, arguments) {
  arguments.set_payoff(Some(self.path_payoff()))
  arguments.set_fixing_dates(self.fixing_dates())
}

///|
impl PathMultiAssetOption with fn is_path_option_expired(self) raise {
  let dates = self.fixing_dates()
  @base.ql_require(!dates.is_empty(), "no dates given")
  @observe.Event::has_occurred(
    @observe.SimpleEvent::new(dates[dates.length() - 1]),
  )
}

///|
impl PathMultiAssetOption with fn setup_expired_path_option(self) {
  @valuation.Instrument::base(self).set_npv(0.0)
}

///|
pub struct PathMultiAssetOptionResults {
  instrument_results : @valuation.InstrumentResults
}

///|
pub fn PathMultiAssetOptionResults::new() -> PathMultiAssetOptionResults {
  { instrument_results: @valuation.InstrumentResults::new(), }
}

///|
pub impl @valuation.PricingEngineResults for PathMultiAssetOptionResults with fn reset(
  self,
) {
  @valuation.PricingEngineResults::reset(self.instrument_results)
}

///|
pub impl @valuation.InstrumentEngineResults for PathMultiAssetOptionResults with fn instrument_results(
  self,
) {
  self.instrument_results
}

///|
/// Pricing engines accepted by path multi-asset options.
pub(open) trait PathMultiAssetOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    PathMultiAssetOptionArguments,
    PathMultiAssetOptionResults,
  ]
}

///|
/// Installs an engine whose argument and result types match this option family.
pub fn[T : PathMultiAssetOption, E : PathMultiAssetOptionEngine] set_path_multi_asset_option_engine(
  option : T,
  engine : E,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    engine.core(),
    fn(arguments) { option.setup_arguments(arguments) },
    fn(results) {
      option
      .path_multi_asset_option_base()
      .set_results(results.instrument_results)
    },
  )
  @valuation.Instrument::set_pricing_engine(option, Some(binding))
}
