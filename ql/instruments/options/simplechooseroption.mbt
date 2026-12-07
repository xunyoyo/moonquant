// Ported from QuantLib v1.44 ql/instruments/simplechooseroption.hpp.
// Ported from QuantLib v1.44 ql/instruments/simplechooseroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct SimpleChooserOption {
  option : @instruments.OneAssetOption
  priv payoff : @instruments.PlainVanillaPayoff
  priv choosing_date : @time.Date
}

///|
pub fn SimpleChooserOption::new(
  choosing_date : @time.Date,
  strike : Double,
  exercise : &@valuation.Exercise,
) -> Self raise @base.QlError {
  let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, strike)
  {
    option: @instruments.OneAssetOption::new(payoff, exercise),
    payoff,
    choosing_date,
  }
}

///|
pub(all) struct SimpleChooserOptionArguments {
  mut payoff : @instruments.PlainVanillaPayoff?
  mut exercise : &@valuation.Exercise?
  mut choosing_date : @time.Date?
}

///|
pub fn SimpleChooserOptionArguments::new() -> Self {
  { payoff: None, exercise: None, choosing_date: None, }
}

///|
pub impl @valuation.PricingEngineArguments for SimpleChooserOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  let exercise = match self.exercise {
    Some(value) => value
    None => @base.ql_fail("no exercise given")
  }
  let choosing_date = self.choosing_date.unwrap_or(@base.null())
  @base.ql_require(!@base.is_null(choosing_date), " no choosing date given")
  @base.ql_require(
    choosing_date < exercise.last_date(),
    "choosing date later than or equal to maturity date",
  )
}

///|
pub fn SimpleChooserOption::setup_arguments(
  self : Self,
  arguments : SimpleChooserOptionArguments,
) -> Unit {
  arguments.payoff = Some(self.payoff)
  arguments.exercise = Some(@valuation.OptionInstrument::exercise(self.option))
  arguments.choosing_date = Some(self.choosing_date)
}

///|
pub impl @observe.Observable for SimpleChooserOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for SimpleChooserOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for SimpleChooserOption with fn is_expired(self) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for SimpleChooserOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for SimpleChooserOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
/// The binding checks argument and result types at compile time (K0035).
pub(open) trait SimpleChooserOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    SimpleChooserOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn SimpleChooserOption::set_pricing_engine(
  self : Self,
  engine : &SimpleChooserOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    SimpleChooserOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) { self.option.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
