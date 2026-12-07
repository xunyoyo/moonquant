// Ported from QuantLib v1.44 ql/instruments/complexchooseroption.hpp.
// Ported from QuantLib v1.44 ql/instruments/complexchooseroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct ComplexChooserOption {
  option : @instruments.OneAssetOption
  choosing_date : @time.Date
  strike_call : Double
  strike_put : Double
  exercise_call : &@valuation.Exercise
  exercise_put : &@valuation.Exercise
}

///|
pub fn ComplexChooserOption::new(
  choosing_date : @time.Date,
  strike_call : Double,
  strike_put : Double,
  exercise_call : &@valuation.Exercise,
  exercise_put : &@valuation.Exercise,
) -> ComplexChooserOption raise @base.QlError {
  let payoff = @instruments.PlainVanillaPayoff::new(
    @valuation.Call,
    strike_call,
  )
  {
    option: @instruments.OneAssetOption::new(payoff, exercise_call),
    choosing_date,
    strike_call,
    strike_put,
    exercise_call,
    exercise_put,
  }
}

///|
pub struct ComplexChooserOptionArguments {
  mut payoff : &@valuation.Payoff?
  mut exercise : &@valuation.Exercise?
  mut choosing_date : @time.Date?
  mut strike_call : Double?
  mut strike_put : Double?
  mut exercise_call : &@valuation.Exercise?
  mut exercise_put : &@valuation.Exercise?
}

///|
pub fn ComplexChooserOptionArguments::new() -> ComplexChooserOptionArguments {
  {
    payoff: None,
    exercise: None,
    choosing_date: None,
    strike_call: None,
    strike_put: None,
    exercise_call: None,
    exercise_put: None,
  }
}

///|
pub impl @valuation.PricingEngineArguments for ComplexChooserOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(self.exercise is Some(_), "no exercise given")
  let choosing_date = match self.choosing_date {
    Some(date) => date
    None => @base.ql_fail("no choosing date given")
  }
  let call_exercise = match self.exercise_call {
    Some(exercise) => exercise
    None => @base.ql_fail("no call exercise given")
  }
  @base.ql_require(
    choosing_date != Default::default(),
    " no choosing date given",
  )
  @base.ql_require(
    choosing_date < @valuation.Exercise::last_date(call_exercise),
    "choosing date later than or equal to Call maturity date",
  )
  let put_exercise = match self.exercise_put {
    Some(exercise) => exercise
    None => @base.ql_fail("no put exercise given")
  }
  @base.ql_require(
    choosing_date < @valuation.Exercise::last_date(put_exercise),
    "choosing date later than or equal to Put maturity date",
  )
}

///|
pub fn ComplexChooserOption::setup_arguments(
  self : ComplexChooserOption,
  arguments : ComplexChooserOptionArguments,
) -> Unit {
  arguments.payoff = Some(@valuation.OptionInstrument::payoff(self.option))
  arguments.exercise = Some(@valuation.OptionInstrument::exercise(self.option))
  arguments.choosing_date = Some(self.choosing_date)
  arguments.strike_call = Some(self.strike_call)
  arguments.strike_put = Some(self.strike_put)
  arguments.exercise_call = Some(self.exercise_call)
  arguments.exercise_put = Some(self.exercise_put)
}

///|
pub impl @observe.Observable for ComplexChooserOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for ComplexChooserOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for ComplexChooserOption with fn is_expired(self) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for ComplexChooserOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for ComplexChooserOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
/// The argument type is checked by the engine binding (K0035).
pub(open) trait ComplexChooserOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    ComplexChooserOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn ComplexChooserOption::set_pricing_engine(
  self : ComplexChooserOption,
  engine : &ComplexChooserOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    ComplexChooserOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) {
      @instruments.OneAssetOption::fetch_results(self.option, results)
    },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
