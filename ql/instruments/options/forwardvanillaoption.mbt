// Ported from QuantLib v1.44 ql/instruments/forwardvanillaoption.hpp.
// Ported from QuantLib v1.44 ql/instruments/forwardvanillaoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
/// Composes forward-start terms with an engine's base arguments.
pub struct ForwardOptionArguments[A] {
  base_arguments : A
  priv exercise_of : (A) -> &@valuation.Exercise?
  mut moneyness : Double?
  mut reset_date : @time.Date?
}

///|
/// Supplies typed access to the exercise inherited by the C++ template.
pub fn[A] ForwardOptionArguments::new(
  base_arguments : A,
  exercise_of : (A) -> &@valuation.Exercise?,
  moneyness? : Double,
  reset_date? : @time.Date,
) -> ForwardOptionArguments[A] {
  { base_arguments, exercise_of, moneyness, reset_date, }
}

///|
pub fn ForwardOptionArguments::for_vanilla() -> ForwardOptionArguments[
  @valuation.OptionArguments,
] {
  ForwardOptionArguments::new(@valuation.OptionArguments::new(), fn(arguments) {
    arguments.exercise
  })
}

///|
pub impl[A : @valuation.PricingEngineArguments] @valuation.PricingEngineArguments for ForwardOptionArguments[
  A,
] with fn validate(self) raise {
  @valuation.PricingEngineArguments::validate(self.base_arguments)
  let moneyness = match self.moneyness {
    Some(value) => value
    None => @base.ql_fail("null moneyness given")
  }
  @base.ql_require(moneyness > 0.0, "negative or zero moneyness given")
  let reset_date = match self.reset_date {
    Some(date) => date
    None => @base.ql_fail("null reset date given")
  }
  @base.ql_require(reset_date != Default::default(), "null reset date given")
  let today = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  @base.ql_require(reset_date >= today, "reset date in the past")
  let exercise = match (self.exercise_of)(self.base_arguments) {
    Some(exercise) => exercise
    None => @base.ql_fail("no exercise given")
  }
  @base.ql_require(
    @valuation.Exercise::last_date(exercise) > reset_date,
    "reset date later or equal to maturity",
  )
}

///|
pub struct ForwardVanillaOption {
  option : @instruments.OneAssetOption
  moneyness : Double
  reset_date : @time.Date
}

///|
pub fn ForwardVanillaOption::new(
  moneyness : Double,
  reset_date : @time.Date,
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
) -> ForwardVanillaOption raise @base.QlError {
  {
    option: @instruments.OneAssetOption::new(payoff, exercise),
    moneyness,
    reset_date,
  }
}

///|
pub fn ForwardVanillaOption::setup_arguments(
  self : ForwardVanillaOption,
  arguments : ForwardOptionArguments[@valuation.OptionArguments],
) -> Unit {
  @valuation.OptionInstrument::setup_arguments(
    self.option,
    arguments.base_arguments,
  )
  arguments.moneyness = Some(self.moneyness)
  arguments.reset_date = Some(self.reset_date)
}

///|
pub fn ForwardVanillaOption::fetch_results(
  self : ForwardVanillaOption,
  results : @instruments.OneAssetOptionResults,
) -> Unit {
  @instruments.OneAssetOption::fetch_results(self.option, results)
}

///|
pub impl @observe.Observable for ForwardVanillaOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for ForwardVanillaOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for ForwardVanillaOption with fn is_expired(self) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for ForwardVanillaOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for ForwardVanillaOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
/// The argument type is checked by the engine binding (K0035).
pub(open) trait ForwardVanillaOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    ForwardOptionArguments[@valuation.OptionArguments],
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn ForwardVanillaOption::set_pricing_engine(
  self : ForwardVanillaOption,
  engine : &ForwardVanillaOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    ForwardVanillaOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) { self.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
