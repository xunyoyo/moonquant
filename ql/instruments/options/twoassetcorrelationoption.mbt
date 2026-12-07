// Ported from QuantLib v1.44 ql/instruments/twoassetcorrelationoption.hpp.
// Ported from QuantLib v1.44 ql/instruments/twoassetcorrelationoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct TwoAssetCorrelationOption {
  option : @instruments.MultiAssetOption
  strike2 : Double
}

///|
pub struct TwoAssetCorrelationOptionArguments {
  mut payoff : &@valuation.Payoff?
  mut exercise : &@valuation.Exercise?
  mut strike2 : Double?
}

///|
pub fn TwoAssetCorrelationOptionArguments::new() -> Self {
  { payoff: None, exercise: None, strike2: None, }
}

///|
pub impl @valuation.PricingEngineArguments for TwoAssetCorrelationOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(self.exercise is Some(_), "no exercise given")
  @base.ql_require(self.strike2 is Some(_), "no X2 given")
}

///|
pub fn TwoAssetCorrelationOption::new(
  option_type : @valuation.OptionType,
  strike1 : Double,
  strike2 : Double,
  exercise : &@valuation.Exercise,
) -> Self raise @base.QlError {
  let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike1)
  { option: @instruments.MultiAssetOption::new(payoff, exercise), strike2, }
}

///|
pub fn TwoAssetCorrelationOption::setup_arguments(
  self : Self,
  args : TwoAssetCorrelationOptionArguments,
) -> Unit {
  args.payoff = Some(@valuation.OptionInstrument::payoff(self.option))
  args.exercise = Some(@valuation.OptionInstrument::exercise(self.option))
  args.strike2 = Some(self.strike2)
}

///|
pub impl @observe.Observable for TwoAssetCorrelationOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for TwoAssetCorrelationOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for TwoAssetCorrelationOption with fn is_expired(
  self,
) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for TwoAssetCorrelationOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for TwoAssetCorrelationOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
pub(open) trait TwoAssetCorrelationOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    TwoAssetCorrelationOptionArguments,
    @instruments.MultiAssetOptionResults,
  ]
}

///|
pub fn TwoAssetCorrelationOption::set_pricing_engine(
  self : Self,
  engine : &TwoAssetCorrelationOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    TwoAssetCorrelationOptionEngine::core(engine),
    fn(args) { self.setup_arguments(args) },
    fn(results) {
      @instruments.MultiAssetOption::fetch_results(self.option, results)
    },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
