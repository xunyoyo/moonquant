// Ported from QuantLib v1.44 ql/experimental/varianceoption/varianceoption.hpp.
// Ported from QuantLib v1.44 ql/experimental/varianceoption/varianceoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 StatPro Italia srl

///|
/// Holds the protected C++ variance option terms for derived instruments (K0016).
pub(all) struct VarianceOptionBase {
  priv instrument_base : @valuation.InstrumentBase
  mut payoff : &@valuation.Payoff?
  mut notional : Double
  mut start_date : @time.Date
  mut maturity_date : @time.Date
}

///|
pub fn VarianceOptionBase::new(
  payoff : &@valuation.Payoff?,
  notional : Double,
  start_date : @time.Date,
  maturity_date : @time.Date,
) -> Self raise @base.QlError {
  {
    instrument_base: @valuation.InstrumentBase::new(),
    payoff,
    notional,
    start_date,
    maturity_date,
  }
}

///|
pub fn VarianceOptionBase::instrument(self : Self) -> @valuation.InstrumentBase {
  self.instrument_base
}

///|
/// Derived types can delegate their Instrument::is_expired slot here (K0055).
pub fn VarianceOptionBase::is_expired(self : Self) -> Bool raise @base.QlError {
  @observe.Event::has_occurred(@observe.SimpleEvent::new(self.maturity_date))
}

///|
/// The base implementation of C++ VarianceOption::setupArguments. The typed
/// argument family checks `wrong argument type` at compile time (K0035).
pub fn VarianceOptionBase::setup_arguments(
  self : Self,
  arguments : VarianceOptionArguments,
) -> Unit {
  arguments.payoff = self.payoff
  arguments.notional = self.notional
  arguments.start_date = self.start_date
  arguments.maturity_date = self.maturity_date
}

///|
pub(open) trait VarianceOptionInstrument: @valuation.Instrument {
  fn variance_option_base(Self) -> VarianceOptionBase
  fn setup_arguments(Self, VarianceOptionArguments) -> Unit raise = _
}

///|
impl VarianceOptionInstrument with fn setup_arguments(self, arguments) {
  self.variance_option_base().setup_arguments(arguments)
}

///|
/// A variance option. This instrument does not manage seasoned variance options.
pub struct VarianceOption {
  priv terms : VarianceOptionBase
}

///|
pub fn VarianceOption::new(
  payoff : &@valuation.Payoff?,
  notional : Double,
  start_date : @time.Date,
  maturity_date : @time.Date,
) -> Self raise @base.QlError {
  {
    terms: VarianceOptionBase::new(payoff, notional, start_date, maturity_date),
  }
}

///|
pub fn VarianceOption::start_date(self : Self) -> @time.Date {
  self.terms.start_date
}

///|
pub fn VarianceOption::maturity_date(self : Self) -> @time.Date {
  self.terms.maturity_date
}

///|
pub fn VarianceOption::notional(self : Self) -> Double {
  self.terms.notional
}

///|
pub fn VarianceOption::payoff(self : Self) -> &@valuation.Payoff? {
  self.terms.payoff
}

///|
pub fn VarianceOption::is_expired(self : Self) -> Bool raise @base.QlError {
  self.terms.is_expired()
}

///|
pub fn VarianceOption::setup_arguments(
  self : Self,
  arguments : VarianceOptionArguments,
) -> Unit {
  self.terms.setup_arguments(arguments)
}

///|
pub impl @observe.Observable for VarianceOption with fn node(self) {
  self.terms.instrument().node()
}

///|
pub impl @valuation.Instrument for VarianceOption with fn base(self) {
  self.terms.instrument()
}

///|
pub impl @valuation.Instrument for VarianceOption with fn is_expired(self) raise {
  self.is_expired()
}

///|
pub impl VarianceOptionInstrument for VarianceOption with fn variance_option_base(
  self,
) {
  self.terms
}

///|
pub(all) struct VarianceOptionArguments {
  mut payoff : &@valuation.Payoff?
  mut notional : Double
  mut start_date : @time.Date
  mut maturity_date : @time.Date
}

///|
pub fn VarianceOptionArguments::new() -> Self {
  {
    payoff: None,
    notional: @base.null(),
    start_date: @base.null(),
    maturity_date: @base.null(),
  }
}

///|
pub fn VarianceOptionArguments::validate(
  self : Self,
) -> Unit raise @base.QlError {
  @base.ql_require(self.payoff is Some(_), "no strike given")
  @base.ql_require(!@base.is_null(self.notional), "no notional given")
  @base.ql_require(self.notional > 0.0, "negative or null notional given")
  @base.ql_require(!@base.is_null(self.start_date), "null start date given")
  @base.ql_require(
    !@base.is_null(self.maturity_date),
    "null maturity date given",
  )
}

///|
pub impl @valuation.PricingEngineArguments for VarianceOptionArguments with fn validate(
  self,
) {
  self.validate()
}

///|
/// VarianceOption::results uses the standard instrument results.
pub type VarianceOptionResults = @valuation.InstrumentResults

///|
/// The typed engine family corresponding to C++ VarianceOption::engine.
pub(open) trait VarianceOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    VarianceOptionArguments,
    VarianceOptionResults,
  ]
}

///|
pub fn set_variance_option_pricing_engine(
  option : &VarianceOptionInstrument,
  engine : &VarianceOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    VarianceOptionEngine::core(engine),
    fn(arguments) raise {
      VarianceOptionInstrument::setup_arguments(option, arguments)
    },
    fn(_results) { () },
  )
  @valuation.Instrument::set_pricing_engine(option, Some(binding))
}

///|
pub fn VarianceOption::set_pricing_engine(
  self : Self,
  engine : &VarianceOptionEngine,
) -> Unit raise @base.QlError {
  set_variance_option_pricing_engine(self, engine)
}
