// Ported from QuantLib v1.44 ql/instruments/lookbackoption.hpp.
// Ported from QuantLib v1.44 ql/instruments/lookbackoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Warren Chou
// Copyright (C) 2007 StatPro Italia srl
// Copyright (C) 2014 Francois Botha

///|
pub struct ContinuousFloatingLookbackOption {
  option : @instruments.OneAssetOption
  payoff : &@instruments.TypePayoff
  minmax : Double
}

///|
pub fn ContinuousFloatingLookbackOption::new(
  minmax : Double,
  payoff : &@instruments.TypePayoff,
  exercise : &@valuation.Exercise,
) -> Self raise @base.QlError {
  {
    option: @instruments.OneAssetOption::new(payoff, exercise),
    payoff,
    minmax,
  }
}

///|
pub struct ContinuousFixedLookbackOption {
  option : @instruments.OneAssetOption
  payoff : &@instruments.StrikedTypePayoff
  minmax : Double
}

///|
pub fn ContinuousFixedLookbackOption::new(
  minmax : Double,
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
) -> Self raise @base.QlError {
  {
    option: @instruments.OneAssetOption::new(payoff, exercise),
    payoff,
    minmax,
  }
}

///|
pub struct ContinuousPartialFloatingLookbackOption {
  option : ContinuousFloatingLookbackOption
  lambda : Double
  lookback_period_end : @time.Date
}

///|
pub fn ContinuousPartialFloatingLookbackOption::new(
  minmax : Double,
  lambda : Double,
  lookback_period_end : @time.Date,
  payoff : &@instruments.TypePayoff,
  exercise : &@valuation.Exercise,
) -> Self raise @base.QlError {
  {
    option: ContinuousFloatingLookbackOption::new(minmax, payoff, exercise),
    lambda,
    lookback_period_end,
  }
}

///|
pub struct ContinuousPartialFixedLookbackOption {
  option : ContinuousFixedLookbackOption
  lookback_period_start : @time.Date
}

///|
pub fn ContinuousPartialFixedLookbackOption::new(
  lookback_period_start : @time.Date,
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
) -> Self raise @base.QlError {
  {
    option: ContinuousFixedLookbackOption::new(0.0, payoff, exercise),
    lookback_period_start,
  }
}

///|
pub(all) struct ContinuousFloatingLookbackOptionArguments {
  mut payoff : &@valuation.Payoff?
  mut exercise : &@valuation.Exercise?
  mut minmax : Double?
}

///|
pub fn ContinuousFloatingLookbackOptionArguments::new() -> Self {
  { payoff: None, exercise: None, minmax: None, }
}

///|
pub impl @valuation.PricingEngineArguments for ContinuousFloatingLookbackOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(self.exercise is Some(_), "no exercise given")
  validate_lookback_minmax(self.minmax)
}

///|
pub(all) struct ContinuousFixedLookbackOptionArguments {
  mut payoff : &@valuation.Payoff?
  mut exercise : &@valuation.Exercise?
  mut minmax : Double?
}

///|
pub fn ContinuousFixedLookbackOptionArguments::new() -> Self {
  { payoff: None, exercise: None, minmax: None, }
}

///|
pub impl @valuation.PricingEngineArguments for ContinuousFixedLookbackOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(self.exercise is Some(_), "no exercise given")
  validate_lookback_minmax(self.minmax)
}

///|
fn validate_lookback_minmax(value : Double?) -> Unit raise @base.QlError {
  let minmax = value.unwrap_or(@base.null())
  @base.ql_require(!@base.is_null(minmax), "null prior extremum")
  @base.ql_require(
    minmax >= 0.0,
    "nonnegative prior extremum required: \{minmax} not allowed",
  )
}

///|
pub(all) struct ContinuousPartialFloatingLookbackOptionArguments {
  mut payoff : &@valuation.Payoff?
  mut exercise : &@valuation.Exercise?
  mut minmax : Double?
  mut lambda : Double?
  mut lookback_period_end : @time.Date?
}

///|
pub fn ContinuousPartialFloatingLookbackOptionArguments::new() -> Self {
  {
    payoff: None,
    exercise: None,
    minmax: None,
    lambda: None,
    lookback_period_end: None,
  }
}

///|
pub impl @valuation.PricingEngineArguments for ContinuousPartialFloatingLookbackOptionArguments with fn validate(
  self,
) raise {
  guard self.payoff is Some(payoff) else { @base.ql_fail("no payoff given") }
  let exercise = match self.exercise {
    Some(value) => value
    None => @base.ql_fail("no exercise given")
  }
  validate_lookback_minmax(self.minmax)
  @base.ql_require(
    @valuation.Exercise::type_(exercise) == @valuation.European,
    "European exercise required",
  )
  let end_date = self.lookback_period_end.unwrap_or(@base.null())
  @base.ql_require(
    end_date <= @valuation.Exercise::last_date(exercise),
    "lookback start date must be earlier than exercise date",
  )
  match @valuation.Payoff::floating_option_type(payoff) {
    None => @base.ql_require(false, "floating strike payoff required")
    Some(@valuation.Call) =>
      @base.ql_require(
        self.lambda is Some(lambda) && lambda >= 1.0,
        "lambda should be greater than or equal to 1 for calls",
      )
    Some(@valuation.Put) =>
      @base.ql_require(
        self.lambda is Some(lambda) && lambda <= 1.0,
        "lambda should be smaller than or equal to 1 for puts",
      )
  }
}

///|
pub(all) struct ContinuousPartialFixedLookbackOptionArguments {
  mut payoff : &@valuation.Payoff?
  mut exercise : &@valuation.Exercise?
  mut minmax : Double?
  mut lookback_period_start : @time.Date?
}

///|
pub fn ContinuousPartialFixedLookbackOptionArguments::new() -> Self {
  { payoff: None, exercise: None, minmax: None, lookback_period_start: None, }
}

///|
pub impl @valuation.PricingEngineArguments for ContinuousPartialFixedLookbackOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  let exercise = match self.exercise {
    Some(value) => value
    None => @base.ql_fail("no exercise given")
  }
  validate_lookback_minmax(self.minmax)
  @base.ql_require(
    @valuation.Exercise::type_(exercise) == @valuation.European,
    "European exercise required",
  )
  let start_date = self.lookback_period_start.unwrap_or(@base.null())
  @base.ql_require(
    start_date <= @valuation.Exercise::last_date(exercise),
    "lookback start date must be earlier than exercise date",
  )
}

///|
pub fn ContinuousFloatingLookbackOption::setup_arguments(
  self : Self,
  arguments : ContinuousFloatingLookbackOptionArguments,
) -> Unit {
  arguments.payoff = Some(@valuation.OptionInstrument::payoff(self))
  arguments.exercise = Some(@valuation.OptionInstrument::exercise(self.option))
  arguments.minmax = Some(self.minmax)
}

///|
pub fn ContinuousFixedLookbackOption::setup_arguments(
  self : Self,
  arguments : ContinuousFixedLookbackOptionArguments,
) -> Unit {
  arguments.payoff = Some(@valuation.OptionInstrument::payoff(self))
  arguments.exercise = Some(@valuation.OptionInstrument::exercise(self.option))
  arguments.minmax = Some(self.minmax)
}

///|
pub fn ContinuousPartialFloatingLookbackOption::setup_arguments(
  self : Self,
  arguments : ContinuousPartialFloatingLookbackOptionArguments,
) -> Unit {
  arguments.payoff = Some(@valuation.OptionInstrument::payoff(self))
  arguments.exercise = Some(@valuation.OptionInstrument::exercise(self))
  arguments.minmax = Some(self.option.minmax)
  arguments.lambda = Some(self.lambda)
  arguments.lookback_period_end = Some(self.lookback_period_end)
}

///|
pub fn ContinuousPartialFixedLookbackOption::setup_arguments(
  self : Self,
  arguments : ContinuousPartialFixedLookbackOptionArguments,
) -> Unit {
  arguments.payoff = Some(@valuation.OptionInstrument::payoff(self))
  arguments.exercise = Some(@valuation.OptionInstrument::exercise(self))
  arguments.minmax = Some(self.option.minmax)
  arguments.lookback_period_start = Some(self.lookback_period_start)
}

///|
pub impl @observe.Observable for ContinuousFloatingLookbackOption with fn node(
  self,
) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for ContinuousFloatingLookbackOption with fn base(
  self,
) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for ContinuousFloatingLookbackOption with fn is_expired(
  self,
) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for ContinuousFloatingLookbackOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for ContinuousFloatingLookbackOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
/// The binding checks argument and result types at compile time (K0035).
pub(open) trait ContinuousFloatingLookbackOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    ContinuousFloatingLookbackOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn ContinuousFloatingLookbackOption::set_pricing_engine(
  self : Self,
  engine : &ContinuousFloatingLookbackOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    ContinuousFloatingLookbackOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) { self.option.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub impl @observe.Observable for ContinuousFixedLookbackOption with fn node(
  self,
) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for ContinuousFixedLookbackOption with fn base(
  self,
) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for ContinuousFixedLookbackOption with fn is_expired(
  self,
) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for ContinuousFixedLookbackOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for ContinuousFixedLookbackOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
/// The binding checks argument and result types at compile time (K0035).
pub(open) trait ContinuousFixedLookbackOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    ContinuousFixedLookbackOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn ContinuousFixedLookbackOption::set_pricing_engine(
  self : Self,
  engine : &ContinuousFixedLookbackOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    ContinuousFixedLookbackOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) { self.option.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub impl @observe.Observable for ContinuousPartialFloatingLookbackOption with fn node(
  self,
) {
  @observe.Observable::node(self.option.option)
}

///|
pub impl @valuation.Instrument for ContinuousPartialFloatingLookbackOption with fn base(
  self,
) {
  @valuation.Instrument::base(self.option.option)
}

///|
pub impl @valuation.Instrument for ContinuousPartialFloatingLookbackOption with fn is_expired(
  self,
) raise {
  @valuation.Instrument::is_expired(self.option.option)
}

///|
pub impl @valuation.Instrument for ContinuousPartialFloatingLookbackOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option.option)
}

///|
pub impl @valuation.OptionInstrument for ContinuousPartialFloatingLookbackOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option.option)
}

///|
/// The binding checks argument and result types at compile time (K0035).
pub(open) trait ContinuousPartialFloatingLookbackOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    ContinuousPartialFloatingLookbackOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn ContinuousPartialFloatingLookbackOption::set_pricing_engine(
  self : Self,
  engine : &ContinuousPartialFloatingLookbackOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    ContinuousPartialFloatingLookbackOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) { self.option.option.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub impl @observe.Observable for ContinuousPartialFixedLookbackOption with fn node(
  self,
) {
  @observe.Observable::node(self.option.option)
}

///|
pub impl @valuation.Instrument for ContinuousPartialFixedLookbackOption with fn base(
  self,
) {
  @valuation.Instrument::base(self.option.option)
}

///|
pub impl @valuation.Instrument for ContinuousPartialFixedLookbackOption with fn is_expired(
  self,
) raise {
  @valuation.Instrument::is_expired(self.option.option)
}

///|
pub impl @valuation.Instrument for ContinuousPartialFixedLookbackOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option.option)
}

///|
pub impl @valuation.OptionInstrument for ContinuousPartialFixedLookbackOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option.option)
}

///|
/// The binding checks argument and result types at compile time (K0035).
pub(open) trait ContinuousPartialFixedLookbackOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    ContinuousPartialFixedLookbackOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn ContinuousPartialFixedLookbackOption::set_pricing_engine(
  self : Self,
  engine : &ContinuousPartialFixedLookbackOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    ContinuousPartialFixedLookbackOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) { self.option.option.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
