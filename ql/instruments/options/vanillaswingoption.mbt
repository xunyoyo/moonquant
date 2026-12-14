// Ported from QuantLib v1.44 ql/instruments/vanillaswingoption.hpp.
// Ported from QuantLib v1.44 ql/instruments/vanillaswingoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010, 2011 Klaus Spanderen

///|
pub struct SwingExercise {
  priv exercise : @valuation.BermudanExercise
  priv seconds_values : Array[Int32]
}

///|
pub fn SwingExercise::new(
  dates : Array[@time.Date],
  seconds? : Array[Int32],
) -> Self raise @base.QlError {
  let exercise = @valuation.BermudanExercise::new(dates[:])
  let sorted_dates = @valuation.Exercise::dates(exercise).to_owned()
  let seconds_values = match seconds {
    Some(values) if values.length() == 0 =>
      Array::make(sorted_dates.length(), 0)
    Some(values) => values.copy()
    None => Array::make(sorted_dates.length(), 0)
  }
  @base.ql_require(
    sorted_dates.length() == seconds_values.length(),
    "dates and seconds must have the same size",
  )
  for i in 0..<seconds_values.length() {
    @base.ql_require(
      seconds_values[i] < 86400 && seconds_values[i] >= 0,
      "a date can not have more than 24*3600 seconds",
    )
    if i > 0 {
      @base.ql_require(
        sorted_dates[i - 1] < sorted_dates[i] ||
        (
          sorted_dates[i - 1] == sorted_dates[i] &&
          seconds_values[i - 1] < seconds_values[i]
        ),
        "date times must be sorted",
      )
    }
  }
  { exercise, seconds_values, }
}

///|
pub fn SwingExercise::new_range(
  from : @time.Date,
  to : @time.Date,
  step_size_seconds : Int32,
) -> Self raise @base.QlError {
  @base.ql_require(step_size_seconds > 0, "step size must be positive")
  let dates = []
  let seconds_values = []
  let mut date = from
  let mut seconds = 0
  while date <= to {
    dates.push(date)
    seconds_values.push(seconds)
    seconds += step_size_seconds
    if seconds >= 86400 {
      date = date.add_days(1)
      seconds = seconds % 86400
    }
  }
  SwingExercise::new(dates, seconds=seconds_values)
}

///|
pub fn SwingExercise::seconds(self : Self) -> Array[Int32] {
  self.seconds_values.copy()
}

///|
pub fn SwingExercise::exercise_times(
  self : Self,
  day_counter : @time.DayCounter,
  reference_date : @time.Date,
) -> Array[Double] raise @base.QlError {
  let dates = @valuation.Exercise::dates(self.exercise)
  let times = []
  for i in 0..<dates.length() {
    let date = dates[i]
    let time = @time.DayCounter::year_fraction(
      day_counter, reference_date, date,
    )
    let next_day = date.add_days(1)
    let day_fraction = @time.DayCounter::year_fraction(
        day_counter, reference_date, next_day,
      ) -
      time
    let exercise_time = time +
      day_fraction * self.seconds_values[i].to_double() / 86400.0
    @base.ql_require(
      exercise_time >= 0.0,
      "exercise dates must not contain past date",
    )
    times.push(exercise_time)
  }
  times
}

///|
let swing_exercise_slot : Ref[SwingExercise?] = Ref(None)

///|
/// Recovers the concrete SwingExercise published by the current exercise (D0396, K0056).
pub fn as_swing_exercise(exercise : &@valuation.Exercise) -> SwingExercise? {
  swing_exercise_slot.val = None
  @valuation.Exercise::publish_self(exercise)
  let result = swing_exercise_slot.val
  swing_exercise_slot.val = None
  result
}

///|
pub impl @valuation.Exercise for SwingExercise with fn publish_self(self) {
  swing_exercise_slot.val = Some(self)
}

///|
pub impl @valuation.Exercise for SwingExercise with fn base(self) {
  @valuation.Exercise::base(self.exercise)
}

///|
pub impl @valuation.Exercise for SwingExercise with fn dates(self) {
  @valuation.Exercise::dates(self.exercise)
}

///|
pub impl @valuation.EarlyExercise for SwingExercise with fn payoff_at_expiry(
  self,
) {
  @valuation.EarlyExercise::payoff_at_expiry(self.exercise)
}

///|
pub struct VanillaForwardPayoff {
  payoff_base : @instruments.StrikedTypePayoffBase
}

///|
pub fn VanillaForwardPayoff::new(
  option_type : @valuation.OptionType,
  strike : Double,
) -> Self {
  { payoff_base: @instruments.StrikedTypePayoffBase::new(option_type, strike), }
}

///|
pub fn VanillaForwardPayoff::operator(
  self : Self,
  price : Double,
) -> Double raise {
  match self.payoff_base.type_payoff_base.option_type {
    Call => price - self.payoff_base.strike
    Put => self.payoff_base.strike - price
  }
}

///|
pub impl @instruments.StrikedTypePayoff for VanillaForwardPayoff with fn striked_type_payoff_base(
  self,
) {
  self.payoff_base
}

///|
pub impl @instruments.TypePayoff for VanillaForwardPayoff with fn type_payoff_base(
  self,
) {
  self.payoff_base.type_payoff_base
}

///|
pub impl @valuation.Payoff for VanillaForwardPayoff with fn name(self) {
  "ForwardTypePayoff"
}

///|
pub impl @valuation.Payoff for VanillaForwardPayoff with fn description(self) {
  "ForwardTypePayoff " +
  Show::to_string(@instruments.TypePayoff::option_type(self)) +
  ", " +
  @instruments.StrikedTypePayoff::strike(self).to_string() +
  " strike"
}

///|
pub impl @valuation.Payoff for VanillaForwardPayoff with fn evaluate(
  self,
  price,
) raise {
  self.operator(price)
}

///|

///|
pub fn VanillaForwardPayoff::accept(
  self : Self,
  visitor : @observe.Visitor[Self],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl @valuation.Payoff for VanillaForwardPayoff with fn publish_self(self) {
  @instruments.publish_striked_type_payoff(self)
}

///|
pub struct VanillaSwingOption {
  option : @instruments.OneAssetOption
  payoff : &@valuation.Payoff
  exercise : SwingExercise
  min_exercise_rights : Int32
  max_exercise_rights : Int32
}

///|
pub struct VanillaSwingOptionArguments {
  mut payoff : &@instruments.StrikedTypePayoff?
  mut exercise : SwingExercise?
  mut min_exercise_rights : Int32?
  mut max_exercise_rights : Int32?
}

///|
pub fn VanillaSwingOptionArguments::new() -> Self {
  {
    payoff: None,
    exercise: None,
    min_exercise_rights: None,
    max_exercise_rights: None,
  }
}

///|
pub impl @valuation.PricingEngineArguments for VanillaSwingOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  let exercise = match self.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("no exercise given")
  }
  let min_rights = self.min_exercise_rights.unwrap_or(0)
  let max_rights = self.max_exercise_rights.unwrap_or(0)
  @base.ql_require(
    min_rights <= max_rights,
    "minExerciseRights <= maxExerciseRights",
  )
  @base.ql_require(
    @valuation.Exercise::dates(exercise.exercise).length() >= max_rights,
    "number of exercise rights exceeds number of exercise dates",
  )
}

///|
pub fn VanillaSwingOption::new(
  payoff : &@valuation.Payoff,
  exercise : SwingExercise,
  min_exercise_rights : Int32,
  max_exercise_rights : Int32,
) -> Self raise @base.QlError {
  {
    option: @instruments.OneAssetOption::new(payoff, exercise),
    payoff,
    exercise,
    min_exercise_rights,
    max_exercise_rights,
  }
}

///|
pub fn VanillaSwingOption::setup_arguments(
  self : Self,
  arguments : VanillaSwingOptionArguments,
) -> Unit {
  arguments.payoff = @instruments.as_striked_type_payoff(self.payoff)
  arguments.exercise = Some(self.exercise)
  arguments.min_exercise_rights = Some(self.min_exercise_rights)
  arguments.max_exercise_rights = Some(self.max_exercise_rights)
}

///|
pub impl @observe.Observable for VanillaSwingOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for VanillaSwingOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for VanillaSwingOption with fn is_expired(self) raise {
  @observe.Event::has_occurred(
    @observe.SimpleEvent::new(@valuation.Exercise::last_date(self.exercise)),
  )
}

///|
pub impl @valuation.Instrument for VanillaSwingOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for VanillaSwingOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
pub(open) trait VanillaSwingOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    VanillaSwingOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn VanillaSwingOption::set_pricing_engine(
  self : Self,
  engine : &VanillaSwingOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    VanillaSwingOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) {
      @instruments.OneAssetOption::fetch_results(self.option, results)
    },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
