// Ported from QuantLib v1.44 ql/instruments/asianoption.hpp.
// Ported from QuantLib v1.44 ql/instruments/asianoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2004, 2007 StatPro Italia srl
// Copyright (C) 2007 StatPro Italia srl
// Copyright (C) 2025 Kareem Fareed

///|
pub struct ContinuousAveragingAsianOption {
  option : @instruments.OneAssetOption
  payoff : &@instruments.StrikedTypePayoff
  average_type : @instruments.Average
  start_date : @time.Date
}

///|
pub fn ContinuousAveragingAsianOption::new(
  average_type : @instruments.Average,
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
) -> ContinuousAveragingAsianOption raise @base.QlError {
  ContinuousAveragingAsianOption::new_with_start_date(
    average_type,
    Default::default(),
    payoff,
    exercise,
  )
}

///|
pub fn ContinuousAveragingAsianOption::new_with_start_date(
  average_type : @instruments.Average,
  start_date : @time.Date,
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
) -> ContinuousAveragingAsianOption raise @base.QlError {
  {
    option: @instruments.OneAssetOption::new(payoff, exercise),
    payoff,
    average_type,
    start_date,
  }
}

///|
pub struct ContinuousAveragingAsianOptionArguments {
  mut payoff : &@instruments.StrikedTypePayoff?
  mut exercise : &@valuation.Exercise?
  mut average_type : @instruments.Average?
  mut start_date : @time.Date?
}

///|
pub fn ContinuousAveragingAsianOptionArguments::new() -> ContinuousAveragingAsianOptionArguments {
  { payoff: None, exercise: None, average_type: None, start_date: None, }
}

///|
pub impl @valuation.PricingEngineArguments for ContinuousAveragingAsianOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(self.exercise is Some(_), "no exercise given")
  @base.ql_require(self.average_type is Some(_), "unspecified average type")
}

///|
pub fn ContinuousAveragingAsianOption::setup_arguments(
  self : ContinuousAveragingAsianOption,
  arguments : ContinuousAveragingAsianOptionArguments,
) -> Unit {
  arguments.payoff = Some(self.payoff)
  arguments.exercise = Some(@valuation.OptionInstrument::exercise(self.option))
  arguments.average_type = Some(self.average_type)
  arguments.start_date = if self.start_date == Default::default() {
    None
  } else {
    Some(self.start_date)
  }
}

///|
pub struct DiscreteAveragingAsianOption {
  option : @instruments.OneAssetOption
  payoff : &@instruments.StrikedTypePayoff
  average_type : @instruments.Average
  running_accumulator : Double
  past_fixings : Int32
  fixing_dates : Array[@time.Date]
  all_past_fixings_provided : Bool
  all_past_fixings : Array[Double]
}

///|
pub fn DiscreteAveragingAsianOption::new(
  average_type : @instruments.Average,
  running_accumulator : Double,
  past_fixings : Int32,
  fixing_dates : Array[@time.Date],
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
) -> DiscreteAveragingAsianOption raise @base.QlError {
  let fixing_dates = fixing_dates.copy()
  fixing_dates.sort()
  let running_accumulator = if past_fixings == 0 {
    match average_type {
      @instruments.Arithmetic => 0.0
      @instruments.Geometric => 1.0
    }
  } else {
    running_accumulator
  }
  {
    option: @instruments.OneAssetOption::new(payoff, exercise),
    payoff,
    average_type,
    running_accumulator,
    past_fixings,
    fixing_dates,
    all_past_fixings_provided: false,
    all_past_fixings: [],
  }
}

///|
pub fn DiscreteAveragingAsianOption::new_with_past_fixings(
  average_type : @instruments.Average,
  fixing_dates : Array[@time.Date],
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
  all_past_fixings~ : Array[Double] = [],
) -> DiscreteAveragingAsianOption raise @base.QlError {
  {
    option: @instruments.OneAssetOption::new(payoff, exercise),
    payoff,
    average_type,
    running_accumulator: 0.0,
    past_fixings: 0,
    fixing_dates: fixing_dates.copy(),
    all_past_fixings_provided: true,
    all_past_fixings: all_past_fixings.copy(),
  }
}

///|
pub struct DiscreteAveragingAsianOptionArguments {
  mut payoff : &@instruments.StrikedTypePayoff?
  mut exercise : &@valuation.Exercise?
  mut average_type : @instruments.Average?
  mut running_accumulator : Double?
  mut past_fixings : Int32?
  mut fixing_dates : Array[@time.Date]
}

///|
pub fn DiscreteAveragingAsianOptionArguments::new() -> DiscreteAveragingAsianOptionArguments {
  {
    payoff: None,
    exercise: None,
    average_type: None,
    running_accumulator: None,
    past_fixings: None,
    fixing_dates: [],
  }
}

///|
/// Copies the control variate arguments by value (D0229).
pub fn DiscreteAveragingAsianOptionArguments::assign_from(
  self : DiscreteAveragingAsianOptionArguments,
  other : DiscreteAveragingAsianOptionArguments,
) -> Unit {
  self.payoff = other.payoff
  self.exercise = other.exercise
  self.average_type = other.average_type
  self.running_accumulator = other.running_accumulator
  self.past_fixings = other.past_fixings
  self.fixing_dates = other.fixing_dates.copy()
}

///|
pub impl @valuation.PricingEngineArguments for DiscreteAveragingAsianOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(self.exercise is Some(_), "no exercise given")
  @base.ql_require(self.average_type is Some(_), "unspecified average type")
  @base.ql_require(self.past_fixings is Some(_), "null past-fixing number")
  let accumulator = match self.running_accumulator {
    Some(value) => value
    None => @base.ql_fail("null running product")
  }
  match self.average_type {
    Some(@instruments.Arithmetic) =>
      @base.ql_require(accumulator >= 0.0, "non negative running sum required")
    Some(@instruments.Geometric) =>
      @base.ql_require(accumulator > 0.0, "positive running product required")
    None => @base.ql_fail("invalid average type")
  }
}

///|
pub fn DiscreteAveragingAsianOption::setup_arguments(
  self : DiscreteAveragingAsianOption,
  arguments : DiscreteAveragingAsianOptionArguments,
) -> Unit raise @base.QlError {
  let mut running_accumulator = self.running_accumulator
  let mut past_fixings = self.past_fixings
  let mut future_dates = self.fixing_dates.copy()
  if self.all_past_fixings_provided {
    let evaluation_date = match @observe.Settings::current().evaluation_date() {
      Some(date) => date
      None => @time.Date::todays_date()
    }
    past_fixings = 0
    future_dates = []
    for date in self.fixing_dates {
      if date < evaluation_date {
        past_fixings += 1
      } else {
        future_dates.push(date)
      }
    }
    if past_fixings > self.all_past_fixings.length() {
      @base.ql_fail(
        "Not enough past fixings have been provided for the required historical fixing dates",
      )
    }
    running_accumulator = match self.average_type {
      @instruments.Arithmetic => 0.0
      @instruments.Geometric => 1.0
    }
    for index in 0..<past_fixings {
      let fixing = self.all_past_fixings[index]
      running_accumulator = match self.average_type {
        @instruments.Arithmetic => running_accumulator + fixing
        @instruments.Geometric => running_accumulator * fixing
      }
    }
  }
  arguments.payoff = Some(self.payoff)
  arguments.exercise = Some(@valuation.OptionInstrument::exercise(self.option))
  arguments.average_type = Some(self.average_type)
  arguments.running_accumulator = Some(running_accumulator)
  arguments.past_fixings = Some(past_fixings)
  arguments.fixing_dates = future_dates
}

///|
pub impl @observe.Observable for ContinuousAveragingAsianOption with fn node(
  self,
) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for ContinuousAveragingAsianOption with fn base(
  self,
) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for ContinuousAveragingAsianOption with fn is_expired(
  self,
) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for ContinuousAveragingAsianOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for ContinuousAveragingAsianOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
pub impl @observe.Observable for DiscreteAveragingAsianOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for DiscreteAveragingAsianOption with fn base(
  self,
) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for DiscreteAveragingAsianOption with fn is_expired(
  self,
) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for DiscreteAveragingAsianOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for DiscreteAveragingAsianOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
/// The argument type is checked by the engine binding (K0035).
pub(open) trait ContinuousAveragingAsianOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    ContinuousAveragingAsianOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn ContinuousAveragingAsianOption::set_pricing_engine(
  self : ContinuousAveragingAsianOption,
  engine : &ContinuousAveragingAsianOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    ContinuousAveragingAsianOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) {
      @instruments.OneAssetOption::fetch_results(self.option, results)
    },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
/// The argument type is checked by the engine binding (K0035).
pub(open) trait DiscreteAveragingAsianOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    DiscreteAveragingAsianOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn DiscreteAveragingAsianOption::set_pricing_engine(
  self : DiscreteAveragingAsianOption,
  engine : &DiscreteAveragingAsianOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    DiscreteAveragingAsianOptionEngine::core(engine),
    fn(arguments) raise { self.setup_arguments(arguments) },
    fn(results) {
      @instruments.OneAssetOption::fetch_results(self.option, results)
    },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
