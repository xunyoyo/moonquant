// Ported from QuantLib v1.44 ql/instruments/cliquetoption.hpp.
// Ported from QuantLib v1.44 ql/instruments/cliquetoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004, 2007 StatPro Italia srl
// Copyright (C) 2004, 2007 StatPro Italia srl

///|
pub struct CliquetOption {
  option : @instruments.OneAssetOption
  strike_payoff : @instruments.PercentageStrikePayoff
  reset_dates : Array[@time.Date]
}

///|
pub fn CliquetOption::new(
  payoff : @instruments.PercentageStrikePayoff,
  maturity : @valuation.EuropeanExercise,
  reset_dates : Array[@time.Date],
) -> CliquetOption raise @base.QlError {
  {
    option: @instruments.OneAssetOption::new(payoff, maturity),
    strike_payoff: payoff,
    reset_dates: reset_dates.copy(),
  }
}

///|
pub struct CliquetOptionArguments {
  mut payoff : @instruments.PercentageStrikePayoff?
  mut exercise : &@valuation.Exercise?
  mut accrued_coupon : Double?
  mut last_fixing : Double?
  mut local_cap : Double?
  mut local_floor : Double?
  mut global_cap : Double?
  mut global_floor : Double?
  mut reset_dates : Array[@time.Date]
}

///|
pub fn CliquetOptionArguments::new() -> CliquetOptionArguments {
  {
    payoff: None,
    exercise: None,
    accrued_coupon: None,
    last_fixing: None,
    local_cap: None,
    local_floor: None,
    global_cap: None,
    global_floor: None,
    reset_dates: [],
  }
}

///|
pub fn CliquetOptionArguments::set_accrued_coupon(
  self : CliquetOptionArguments,
  value : Double?,
) -> Unit {
  self.accrued_coupon = value
}

///|
pub fn CliquetOptionArguments::set_last_fixing(
  self : CliquetOptionArguments,
  value : Double?,
) -> Unit {
  self.last_fixing = value
}

///|
pub fn CliquetOptionArguments::set_local_cap(
  self : CliquetOptionArguments,
  value : Double?,
) -> Unit {
  self.local_cap = value
}

///|
pub fn CliquetOptionArguments::set_local_floor(
  self : CliquetOptionArguments,
  value : Double?,
) -> Unit {
  self.local_floor = value
}

///|
pub fn CliquetOptionArguments::set_global_cap(
  self : CliquetOptionArguments,
  value : Double?,
) -> Unit {
  self.global_cap = value
}

///|
pub fn CliquetOptionArguments::set_global_floor(
  self : CliquetOptionArguments,
  value : Double?,
) -> Unit {
  self.global_floor = value
}

///|
pub impl @valuation.PricingEngineArguments for CliquetOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(self.exercise is Some(_), "no exercise given")
  @base.ql_require(
    @instruments.StrikedTypePayoff::strike(self.payoff.unwrap()) > 0.0,
    "negative or zero moneyness given",
  )
  @base.ql_require(
    self.accrued_coupon.unwrap_or(0.0) >= 0.0,
    "negative accrued coupon",
  )
  @base.ql_require(self.local_cap.unwrap_or(0.0) >= 0.0, "negative local cap")
  @base.ql_require(
    self.local_floor.unwrap_or(0.0) >= 0.0,
    "negative local floor",
  )
  @base.ql_require(self.global_cap.unwrap_or(0.0) >= 0.0, "negative global cap")
  @base.ql_require(
    self.global_floor.unwrap_or(0.0) >= 0.0,
    "negative global floor",
  )
  @base.ql_require(!self.reset_dates.is_empty(), "no reset dates given")
  let maturity = match self.exercise {
    Some(exercise) => @valuation.Exercise::last_date(exercise)
    None => @base.ql_fail("no exercise given")
  }
  for index in 0..<self.reset_dates.length() {
    @base.ql_require(
      maturity > self.reset_dates[index],
      "reset date greater or equal to maturity",
    )
    @base.ql_require(
      index == 0 || self.reset_dates[index] > self.reset_dates[index - 1],
      "unsorted reset dates",
    )
  }
}

///|
pub fn CliquetOption::setup_arguments(
  self : CliquetOption,
  arguments : CliquetOptionArguments,
) -> Unit {
  arguments.payoff = Some(self.strike_payoff)
  arguments.exercise = Some(@valuation.OptionInstrument::exercise(self.option))
  arguments.reset_dates = self.reset_dates.copy()
}

///|
pub impl @observe.Observable for CliquetOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for CliquetOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for CliquetOption with fn is_expired(self) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for CliquetOption with fn setup_expired(self) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for CliquetOption with fn option_base(self) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
/// The argument type is checked by the engine binding (K0035).
pub(open) trait CliquetOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    CliquetOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn CliquetOption::set_pricing_engine(
  self : CliquetOption,
  engine : &CliquetOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    CliquetOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) {
      @instruments.OneAssetOption::fetch_results(self.option, results)
    },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
