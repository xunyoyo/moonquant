// Ported from QuantLib v1.44 ql/instruments/compoundoption.hpp.
// Ported from QuantLib v1.44 ql/instruments/compoundoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Dimitri Reiswich

///|
pub struct CompoundOption {
  option : @instruments.OneAssetOption
  mother_payoff : &@instruments.StrikedTypePayoff
  daughter_payoff : &@instruments.StrikedTypePayoff
  daughter_exercise : &@valuation.Exercise
}

///|
pub fn CompoundOption::new(
  mother_payoff : &@instruments.StrikedTypePayoff,
  mother_exercise : &@valuation.Exercise,
  daughter_payoff : &@instruments.StrikedTypePayoff,
  daughter_exercise : &@valuation.Exercise,
) -> CompoundOption raise @base.QlError {
  {
    option: @instruments.OneAssetOption::new(mother_payoff, mother_exercise),
    mother_payoff,
    daughter_payoff,
    daughter_exercise,
  }
}

///|
pub struct CompoundOptionArguments {
  mut payoff : &@instruments.StrikedTypePayoff?
  mut exercise : &@valuation.Exercise?
  mut daughter_payoff : &@instruments.StrikedTypePayoff?
  mut daughter_exercise : &@valuation.Exercise?
}

///|
pub fn CompoundOptionArguments::new() -> CompoundOptionArguments {
  {
    payoff: None,
    exercise: None,
    daughter_payoff: None,
    daughter_exercise: None,
  }
}

///|
pub impl @valuation.PricingEngineArguments for CompoundOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(self.exercise is Some(_), "no exercise given")
  @base.ql_require(
    self.daughter_payoff is Some(_),
    "no payoff given for underlying option",
  )
  @base.ql_require(
    self.daughter_exercise is Some(_),
    "no exercise given for underlying option",
  )
  let mother_exercise = self.exercise.unwrap()
  let daughter_exercise = self.daughter_exercise.unwrap()
  @base.ql_require(
    @valuation.Exercise::last_date(mother_exercise) <=
    @valuation.Exercise::last_date(daughter_exercise),
    "maturity of compound option exceeds maturity of underlying option",
  )
}

///|
pub fn CompoundOption::setup_arguments(
  self : CompoundOption,
  arguments : CompoundOptionArguments,
) -> Unit {
  arguments.payoff = Some(self.mother_payoff)
  arguments.exercise = Some(@valuation.OptionInstrument::exercise(self.option))
  arguments.daughter_payoff = Some(self.daughter_payoff)
  arguments.daughter_exercise = Some(self.daughter_exercise)
}

///|
pub impl @observe.Observable for CompoundOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for CompoundOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for CompoundOption with fn is_expired(self) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for CompoundOption with fn setup_expired(self) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for CompoundOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
/// The argument type is checked by the engine binding (K0035).
pub(open) trait CompoundOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    CompoundOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn CompoundOption::set_pricing_engine(
  self : CompoundOption,
  engine : &CompoundOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    CompoundOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) {
      @instruments.OneAssetOption::fetch_results(self.option, results)
    },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
