// Ported from QuantLib v1.44 ql/instruments/vanillastorageoption.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
pub struct VanillaStorageOption {
  option : @instruments.OneAssetOption
  priv payoff : @instruments.NullPayoff
  priv exercise : @valuation.BermudanExercise
  priv capacity : Double
  priv load : Double
  priv change_rate : Double
}

///|
pub fn VanillaStorageOption::new(
  exercise : @valuation.BermudanExercise,
  capacity : Double,
  load : Double,
  change_rate : Double,
) -> Self raise @base.QlError {
  let payoff = @instruments.NullPayoff::new()
  {
    option: @instruments.OneAssetOption::new(payoff, exercise),
    payoff,
    exercise,
    capacity,
    load,
    change_rate,
  }
}

///|
pub(all) struct VanillaStorageOptionArguments {
  mut payoff : @instruments.NullPayoff?
  mut exercise : @valuation.BermudanExercise?
  mut capacity : Double?
  mut load : Double?
  mut change_rate : Double?
}

///|
pub fn VanillaStorageOptionArguments::new() -> Self {
  {
    payoff: None,
    exercise: None,
    capacity: None,
    load: None,
    change_rate: None,
  }
}

///|
pub impl @valuation.PricingEngineArguments for VanillaStorageOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(self.exercise is Some(_), "no exercise given")
  guard (self.capacity, self.load, self.change_rate)
    is (Some(capacity), Some(load), Some(change_rate)) else {
    @base.ql_fail("positive capacity, load and change rate required")
  }
  @base.ql_require(
    capacity > 0.0 && change_rate > 0.0 && load >= 0.0,
    "positive capacity, load and change rate required",
  )
  @base.ql_require(
    load <= capacity && change_rate <= capacity,
    "illegal values load of changeRate",
  )
}

///|
pub fn VanillaStorageOption::setup_arguments(
  self : Self,
  arguments : VanillaStorageOptionArguments,
) -> Unit {
  arguments.payoff = Some(self.payoff)
  arguments.exercise = Some(self.exercise)
  arguments.capacity = Some(self.capacity)
  arguments.load = Some(self.load)
  arguments.change_rate = Some(self.change_rate)
}

///|
pub fn VanillaStorageOption::is_expired(self : Self) -> Bool raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @observe.Observable for VanillaStorageOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for VanillaStorageOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for VanillaStorageOption with fn is_expired(self) raise {
  self.is_expired()
}

///|
pub impl @valuation.Instrument for VanillaStorageOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for VanillaStorageOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
/// The binding checks argument and result types at compile time (K0035).
pub(open) trait VanillaStorageOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    VanillaStorageOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn VanillaStorageOption::set_pricing_engine(
  self : Self,
  engine : &VanillaStorageOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    VanillaStorageOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) { self.option.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
