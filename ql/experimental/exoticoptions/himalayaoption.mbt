// Ported from QuantLib v1.44 ql/experimental/exoticoptions/himalayaoption.hpp.
// Ported from QuantLib v1.44 ql/experimental/exoticoptions/himalayaoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
/// Collects the best remaining asset performance at each fixing.
pub struct HimalayaOption {
  option : @instruments.MultiAssetOption
  priv fixing_dates : Array[@time.Date]
}

///|
pub fn HimalayaOption::new(
  fixing_dates : Array[@time.Date],
  strike : Double,
) -> Self raise @base.QlError {
  let maturity = match fixing_dates.last() {
    Some(date) => date
    None => @base.ql_fail("no fixing dates given")
  }
  let payoff = @instruments.PlainVanillaPayoff::new(Call, strike)
  let exercise = @valuation.EuropeanExercise::new(maturity)
  {
    option: @instruments.MultiAssetOption::new(payoff, exercise),
    fixing_dates: fixing_dates.copy(),
  }
}

///|
pub(all) struct HimalayaOptionArguments {
  base_arguments : @valuation.OptionArguments
  mut fixing_dates : Array[@time.Date]
}

///|
pub fn HimalayaOptionArguments::new() -> Self {
  { base_arguments: @valuation.OptionArguments::new(), fixing_dates: [], }
}

///|
pub impl @valuation.PricingEngineArguments for HimalayaOptionArguments with fn validate(
  self,
) raise {
  @valuation.PricingEngineArguments::validate(self.base_arguments)
  @base.ql_require(!self.fixing_dates.is_empty(), "no fixing dates given")
}

///|
pub struct HimalayaOptionResults {
  base_results : @instruments.MultiAssetOptionResults
}

///|
pub fn HimalayaOptionResults::new() -> Self {
  { base_results: @instruments.MultiAssetOptionResults::new(), }
}

///|
pub impl @valuation.InstrumentEngineResults for HimalayaOptionResults with fn instrument_results(
  self,
) {
  @valuation.InstrumentEngineResults::instrument_results(self.base_results)
}

///|
pub impl @valuation.PricingEngineResults for HimalayaOptionResults with fn reset(
  self,
) {
  @valuation.PricingEngineResults::reset(self.base_results)
}

///|
pub fn HimalayaOption::setup_arguments(
  self : Self,
  arguments : HimalayaOptionArguments,
) -> Unit {
  self.option.setup_arguments(arguments.base_arguments)
  arguments.fixing_dates = self.fixing_dates.copy()
}

///|
/// The binding checks argument and result types at compile time (K0035).
pub(open) trait HimalayaOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    HimalayaOptionArguments,
    HimalayaOptionResults,
  ]
}

///|
pub fn HimalayaOption::set_pricing_engine(
  self : Self,
  engine : &HimalayaOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    HimalayaOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) { self.option.fetch_results(results.base_results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub impl @observe.Observable for HimalayaOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for HimalayaOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for HimalayaOption with fn is_expired(self) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for HimalayaOption with fn setup_expired(self) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for HimalayaOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}
