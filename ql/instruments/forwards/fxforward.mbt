// Ported from QuantLib v1.44 ql/instruments/fxforward.hpp.
// Ported from QuantLib v1.44 ql/instruments/fxforward.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Chirag Desai

///|
/// Typed arguments supplied to an FX forward pricing engine.
pub struct FxForwardArguments {
  mut source_nominal : Double?
  mut source_currency : @currency.Currency
  mut target_nominal : Double?
  mut target_currency : @currency.Currency
  mut maturity_date : @time.Date
  mut pay_source_currency : Bool
  mut settlement_date : @time.Date
}

///|
pub fn FxForwardArguments::new() -> FxForwardArguments {
  {
    source_nominal: None,
    source_currency: Default::default(),
    target_nominal: None,
    target_currency: Default::default(),
    maturity_date: Default::default(),
    pay_source_currency: true,
    settlement_date: Default::default(),
  }
}

///|
pub impl @valuation.PricingEngineArguments for FxForwardArguments with fn validate(
  self,
) raise {
  let source_nominal_is_set = match self.source_nominal {
    Some(value) => !@base.is_null(value)
    None => false
  }
  let target_nominal_is_set = match self.target_nominal {
    Some(value) => !@base.is_null(value)
    None => false
  }
  @base.ql_require(source_nominal_is_set, "source nominal not set")
  @base.ql_require(target_nominal_is_set, "target nominal not set")
  @base.ql_require(!self.source_currency.empty(), "source currency not set")
  @base.ql_require(!self.target_currency.empty(), "target currency not set")
  @base.ql_require(
    self.maturity_date != Default::default(),
    "maturity date not set",
  )
  @base.ql_require(
    self.settlement_date != Default::default(),
    "settlement date not set",
  )
}

///|
/// Typed additional results returned by an FX forward engine.
pub struct FxForwardResults {
  instrument_results : @valuation.InstrumentResults
  mut fair_forward_rate : Double?
  mut npv_source_currency : Double?
  mut npv_target_currency : Double?
}

///|
pub fn FxForwardResults::new() -> FxForwardResults {
  {
    instrument_results: @valuation.InstrumentResults::new(),
    fair_forward_rate: None,
    npv_source_currency: None,
    npv_target_currency: None,
  }
}

///|
/// D0243 adds cross-package result setters while keeping the fields private.
pub fn FxForwardResults::set_fair_forward_rate(
  self : Self,
  value : Double,
) -> Unit {
  self.fair_forward_rate = Some(value)
}

///|
/// D0243 setter for the source currency NPV result.
pub fn FxForwardResults::set_npv_source_currency(
  self : Self,
  value : Double,
) -> Unit {
  self.npv_source_currency = Some(value)
}

///|
/// D0243 setter for the target currency NPV result.
pub fn FxForwardResults::set_npv_target_currency(
  self : Self,
  value : Double,
) -> Unit {
  self.npv_target_currency = Some(value)
}

///|
pub impl @valuation.PricingEngineResults for FxForwardResults with fn reset(
  self,
) {
  self.instrument_results.set_values()
  self.instrument_results.additional_results.clear()
  self.fair_forward_rate = None
  self.npv_source_currency = None
  self.npv_target_currency = None
}

///|
pub impl @valuation.InstrumentEngineResults for FxForwardResults with fn instrument_results(
  self,
) {
  self.instrument_results
}

///|
/// FX forward exchanging two currency notionals on a maturity date.
pub struct FxForward {
  instrument : @valuation.InstrumentBase
  source_nominal : Double
  source_currency : @currency.Currency
  target_nominal : Double
  target_currency : @currency.Currency
  maturity_date : @time.Date
  pay_source_currency : Bool
  settlement_days : Int32
  payment_calendar : @time.Calendar
  mut fair_forward_rate : Double?
  mut npv_source_currency : Double?
  mut npv_target_currency : Double?
}

///|
pub fn FxForward::new(
  source_nominal : Double,
  source_currency : @currency.Currency,
  target_nominal : Double,
  target_currency : @currency.Currency,
  maturity_date : @time.Date,
  pay_source_currency : Bool,
  settlement_days~ : Int32 = 2,
  payment_calendar? : @time.Calendar,
) -> FxForward raise @base.QlError {
  validate_currencies(source_currency, target_currency)
  @base.ql_require(source_nominal > 0.0, "source nominal must be positive")
  @base.ql_require(target_nominal > 0.0, "target nominal must be positive")
  make_fx_forward(
    source_nominal, source_currency, target_nominal, target_currency, maturity_date,
    pay_source_currency, settlement_days, payment_calendar,
  )
}

///|
fn make_fx_forward(
  source_nominal : Double,
  source_currency : @currency.Currency,
  target_nominal : Double,
  target_currency : @currency.Currency,
  maturity_date : @time.Date,
  pay_source_currency : Bool,
  settlement_days : Int32,
  payment_calendar : @time.Calendar?,
) -> FxForward raise @base.QlError {
  let instrument = @valuation.InstrumentBase::new()
  @observe.Node::register_with(
    @valuation.InstrumentBase::node(instrument),
    @observe.Settings::node(),
  )
  let requested_calendar = payment_calendar.unwrap_or(@time.Calendar::new())
  let settlement_calendar = if requested_calendar.empty() {
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new()))
  } else {
    requested_calendar
  }
  {
    instrument,
    source_nominal,
    source_currency,
    target_nominal,
    target_currency,
    maturity_date,
    pay_source_currency,
    settlement_days,
    payment_calendar: settlement_calendar,
    fair_forward_rate: None,
    npv_source_currency: None,
    npv_target_currency: None,
  }
}

///|
pub fn FxForward::with_forward_rate(
  source_nominal : Double,
  source_currency : @currency.Currency,
  target_currency : @currency.Currency,
  forward_rate : Double,
  maturity_date : @time.Date,
  pay_source_currency : Bool,
  settlement_days~ : Int32 = 2,
  payment_calendar? : @time.Calendar,
) -> FxForward raise @base.QlError {
  validate_currencies(source_currency, target_currency)
  @base.ql_require(source_nominal > 0.0, "source nominal must be positive")
  @base.ql_require(forward_rate > 0.0, "forward rate must be positive")
  make_fx_forward(
    source_nominal,
    source_currency,
    source_nominal * forward_rate,
    target_currency,
    maturity_date,
    pay_source_currency,
    settlement_days,
    payment_calendar,
  )
}

///|
pub fn FxForward::source_nominal(self : FxForward) -> Double {
  self.source_nominal
}

///|
pub fn FxForward::source_currency(self : FxForward) -> @currency.Currency {
  self.source_currency
}

///|
pub fn FxForward::target_nominal(self : FxForward) -> Double {
  self.target_nominal
}

///|
pub fn FxForward::target_currency(self : FxForward) -> @currency.Currency {
  self.target_currency
}

///|
pub fn FxForward::maturity_date(self : FxForward) -> @time.Date {
  self.maturity_date
}

///|
pub fn FxForward::pay_source_currency(self : FxForward) -> Bool {
  self.pay_source_currency
}

///|
pub fn FxForward::forward_rate(self : FxForward) -> Double {
  self.target_nominal / self.source_nominal
}

///|
pub fn FxForward::settlement_days(self : FxForward) -> Int32 {
  self.settlement_days
}

///|
pub fn FxForward::settlement_calendar(self : FxForward) -> @time.Calendar {
  self.payment_calendar
}

///|
pub fn FxForward::settlement_date(
  self : FxForward,
) -> @time.Date raise @base.QlError {
  self.payment_calendar.advance(
    fx_evaluation_date(),
    self.settlement_days,
    @time.Days,
  )
}

///|
pub fn FxForward::fair_forward_rate(self : FxForward) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.fair_forward_rate {
    Some(value) if !@base.is_null(value) => value
    None => @base.ql_fail("fair forward rate not available")
    Some(_) => @base.ql_fail("fair forward rate not available")
  }
}

///|
pub fn FxForward::npv_source_currency(self : FxForward) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.npv_source_currency {
    Some(value) if !@base.is_null(value) => value
    None => @base.ql_fail("NPV in source currency not available")
    Some(_) => @base.ql_fail("NPV in source currency not available")
  }
}

///|
pub fn FxForward::npv_target_currency(self : FxForward) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.npv_target_currency {
    Some(value) if !@base.is_null(value) => value
    None => @base.ql_fail("NPV in target currency not available")
    Some(_) => @base.ql_fail("NPV in target currency not available")
  }
}

///|
pub impl @observe.Observable for FxForward with fn node(self) {
  @valuation.InstrumentBase::node(self.instrument)
}

///|
pub impl @valuation.Instrument for FxForward with fn base(self) {
  self.instrument
}

///|
pub impl @valuation.Instrument for FxForward with fn is_expired(self) raise {
  self.maturity_date < fx_evaluation_date()
}

///|
pub fn FxForward::setup_arguments(
  self : FxForward,
  arguments : FxForwardArguments,
) -> Unit raise @base.QlError {
  arguments.source_nominal = Some(self.source_nominal)
  arguments.source_currency = self.source_currency
  arguments.target_nominal = Some(self.target_nominal)
  arguments.target_currency = self.target_currency
  arguments.maturity_date = self.maturity_date
  arguments.pay_source_currency = self.pay_source_currency
  arguments.settlement_date = self.settlement_date()
}

///|
pub fn FxForward::fetch_results(
  self : FxForward,
  results : FxForwardResults,
) -> Unit {
  @valuation.InstrumentBase::set_results(
    self.instrument,
    results.instrument_results,
  )
  self.fair_forward_rate = results.fair_forward_rate
  self.npv_source_currency = results.npv_source_currency
  self.npv_target_currency = results.npv_target_currency
}

///|
pub(open) trait FxForwardEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    FxForwardArguments,
    FxForwardResults,
  ]
}

///|
/// K0035 maps the C++ engine argument/result dynamic casts to this family trait.
pub fn FxForward::set_pricing_engine(
  self : FxForward,
  engine : &FxForwardEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    FxForwardEngine::core(engine),
    fn(arguments) raise { self.setup_arguments(arguments) },
    fn(results) raise { self.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
fn validate_currencies(
  source_currency : @currency.Currency,
  target_currency : @currency.Currency,
) -> Unit raise @base.QlError {
  @base.ql_require(
    !source_currency.empty(),
    "source currency must not be empty",
  )
  @base.ql_require(
    !target_currency.empty(),
    "target currency must not be empty",
  )
  @base.ql_require(
    source_currency != target_currency,
    "source and target currencies must be different",
  )
}

///|
fn fx_evaluation_date() -> @time.Date raise @base.QlError {
  @observe.Settings::current()
  .evaluation_date()
  .unwrap_or(@time.Date::todays_date())
}
