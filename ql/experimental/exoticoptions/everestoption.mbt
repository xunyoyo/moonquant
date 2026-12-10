// Ported from QuantLib v1.44 ql/experimental/exoticoptions/everestoption.hpp.
// Ported from QuantLib v1.44 ql/experimental/exoticoptions/everestoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct EverestOption {
  option : @instruments.MultiAssetOption
  priv notional : Double
  priv guarantee : Double
  priv mut yield_value : Double?
}

///|
pub fn EverestOption::new(
  notional : Double,
  guarantee : Double,
  exercise : &@valuation.Exercise,
) -> Self raise @base.QlError {
  let payoff = @instruments.NullPayoff::new()
  {
    option: @instruments.MultiAssetOption::new(payoff, exercise),
    notional,
    guarantee,
    yield_value: None,
  }
}

///|
pub fn EverestOption::yield(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.yield_value {
    Some(value) if !@base.is_null(value) => value
    _ => @base.ql_fail("yield not provided")
  }
}

///|
pub(all) struct EverestOptionArguments {
  base_arguments : @valuation.OptionArguments
  mut notional : Double?
  mut guarantee : Double?
}

///|
pub fn EverestOptionArguments::new() -> Self {
  {
    base_arguments: @valuation.OptionArguments::new(),
    notional: None,
    guarantee: None,
  }
}

///|
pub impl @valuation.PricingEngineArguments for EverestOptionArguments with fn validate(
  self,
) raise {
  @valuation.PricingEngineArguments::validate(self.base_arguments)
  let notional = self.notional.unwrap_or(@base.null())
  @base.ql_require(!@base.is_null(notional), "no notional given")
  @base.ql_require(notional != 0.0, "null notional given")
  @base.ql_require(
    !@base.is_null(self.guarantee.unwrap_or(@base.null())),
    "no guarantee given",
  )
}

///|
pub(all) struct EverestOptionResults {
  base_results : @instruments.MultiAssetOptionResults
  mut yield : Double?
}

///|
pub fn EverestOptionResults::new() -> Self {
  { base_results: @instruments.MultiAssetOptionResults::new(), yield: None, }
}

///|
pub impl @valuation.InstrumentEngineResults for EverestOptionResults with fn instrument_results(
  self,
) {
  @valuation.InstrumentEngineResults::instrument_results(self.base_results)
}

///|
pub impl @valuation.PricingEngineResults for EverestOptionResults with fn reset(
  self,
) {
  self.reset()
}

///|
pub fn EverestOptionResults::reset(self : Self) -> Unit {
  @valuation.PricingEngineResults::reset(self.base_results)
  self.yield = None
}

///|
pub fn EverestOption::setup_arguments(
  self : Self,
  arguments : EverestOptionArguments,
) -> Unit {
  self.option.setup_arguments(arguments.base_arguments)
  arguments.notional = Some(self.notional)
  arguments.guarantee = Some(self.guarantee)
}

///|
pub fn EverestOption::fetch_results(
  self : Self,
  results : EverestOptionResults,
) -> Unit {
  self.option.fetch_results(results.base_results)
  self.yield_value = results.yield
}

///|
/// The binding checks argument and result types at compile time (K0035).
pub(open) trait EverestOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    EverestOptionArguments,
    EverestOptionResults,
  ]
}

///|
pub fn EverestOption::set_pricing_engine(
  self : Self,
  engine : &EverestOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    EverestOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) { self.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub impl @observe.Observable for EverestOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for EverestOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for EverestOption with fn is_expired(self) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for EverestOption with fn setup_expired(self) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for EverestOption with fn option_base(self) {
  @valuation.OptionInstrument::option_base(self.option)
}
