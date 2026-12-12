// Ported from QuantLib v1.44 ql/instruments/cpicapfloor.hpp.
// Ported from QuantLib v1.44 ql/instruments/cpicapfloor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010, 2011 Chris Kenyon
// Copyright (C) 2021 Ralf Konrad Eckel

///|
/// Arguments passed to a CPI cap or floor pricing engine.
pub(all) struct CPICapFloorArguments {
  mut type_ : @valuation.OptionType?
  mut nominal : Double
  mut start_date : @time.Date
  mut fix_date : @time.Date
  mut pay_date : @time.Date
  mut base_cpi : Double
  mut maturity : @time.Date
  mut fix_calendar : @time.Calendar
  mut pay_calendar : @time.Calendar
  mut fix_convention : @time.BusinessDayConvention
  mut pay_convention : @time.BusinessDayConvention
  mut strike : Double
  mut index : @inflation_index.ZeroInflationIndex?
  mut observation_lag : @time.Period?
  mut observation_interpolation : @inflation_index.InterpolationType
}

///|
pub fn CPICapFloorArguments::new() -> Self {
  {
    type_: None,
    nominal: 0.0,
    start_date: Default::default(),
    fix_date: Default::default(),
    pay_date: Default::default(),
    base_cpi: 0.0,
    maturity: Default::default(),
    fix_calendar: @time.Calendar::new(),
    pay_calendar: @time.Calendar::new(),
    fix_convention: @time.Unadjusted,
    pay_convention: @time.Unadjusted,
    strike: 0.0,
    index: None,
    observation_lag: None,
    observation_interpolation: @inflation_index.Flat,
  }
}

///|
/// QuantLib currently has no argument-level validation for this instrument.
pub fn CPICapFloorArguments::validate(_self : Self) -> Unit raise @base.QlError {
  ()
}

///|
pub impl @valuation.PricingEngineArguments for CPICapFloorArguments with fn validate(
  self,
) raise {
  self.validate()
}

///|
pub(open) trait CPICapFloorEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    CPICapFloorArguments,
    @valuation.InstrumentResults,
  ]
}

///|
/// Protected state corresponding to the C++ CPICapFloor members (K0016).
/// Derived instruments keep this base value and can read or adjust its fields.
pub(all) struct CPICapFloorBase {
  mut instrument_ : @valuation.InstrumentBase
  mut type_ : @valuation.OptionType
  mut nominal_ : Double
  mut start_date_ : @time.Date
  mut fix_date_ : @time.Date
  mut pay_date_ : @time.Date
  mut base_cpi_ : Double
  mut maturity_ : @time.Date
  mut fix_calendar_ : @time.Calendar
  mut fix_convention_ : @time.BusinessDayConvention
  mut pay_calendar_ : @time.Calendar
  mut pay_convention_ : @time.BusinessDayConvention
  mut strike_ : Double
  mut index_ : @inflation_index.ZeroInflationIndex
  mut observation_lag_ : @time.Period
  mut observation_interpolation_ : @inflation_index.InterpolationType
}

///|
pub(open) trait CPICapFloorInstrument: @valuation.Instrument {
  fn cpi_cap_floor_base(Self) -> CPICapFloorBase
}

///|
pub fn CPICapFloorBase::new(
  type_ : @valuation.OptionType,
  nominal : Double,
  start_date : @time.Date,
  base_cpi : Double,
  maturity : @time.Date,
  fix_calendar : @time.Calendar,
  fix_convention : @time.BusinessDayConvention,
  pay_calendar : @time.Calendar,
  pay_convention : @time.BusinessDayConvention,
  strike : Double,
  index : @inflation_index.ZeroInflationIndex,
  observation_lag : @time.Period,
  observation_interpolation : @inflation_index.InterpolationType,
) -> Self raise @base.QlError {
  @base.ql_require(!fix_calendar.empty(), "no fixing calendar passed")
  @base.ql_require(!pay_calendar.empty(), "no payment calendar passed")
  let is_interpolated = @inflation_index.CPI::is_interpolated(
    observation_interpolation,
  )
  let availability_lag = @inflation_index.InflationIndex::availability_lag(
    index,
  )
  if is_interpolated {
    @base.ql_require(
      observation_lag.greater_than(availability_lag),
      "CPIcapfloor's observationLag must be greater than availabilityLag of inflation index: when the observation is effectively linear",
    )
  } else {
    @base.ql_require(
      observation_lag.greater_equal(availability_lag),
      "CPIcapfloor's observationLag must be at least availabilityLag of inflation index: when the observation is effectively flat",
    )
  }
  let instrument = @valuation.InstrumentBase::new()
  @observe.Node::register_with(
    instrument.node(),
    @observe.Observable::node(index),
  )
  {
    instrument_: instrument,
    type_,
    nominal_: nominal,
    start_date_: start_date,
    fix_date_: Default::default(),
    pay_date_: Default::default(),
    base_cpi_: base_cpi,
    maturity_: maturity,
    fix_calendar_: fix_calendar,
    fix_convention_: fix_convention,
    pay_calendar_: pay_calendar,
    pay_convention_: pay_convention,
    strike_: strike,
    index_: index,
    observation_lag_: observation_lag.copy(),
    observation_interpolation_: observation_interpolation,
  }
}

///|
pub fn CPICapFloorBase::instrument(self : Self) -> @valuation.InstrumentBase {
  self.instrument_
}

///|
/// A CPI cap or floor option with a single cumulative payoff.
pub struct CPICapFloor {
  base : CPICapFloorBase
}

///|
pub fn CPICapFloor::new(
  type_ : @valuation.OptionType,
  nominal : Double,
  start_date : @time.Date,
  base_cpi : Double,
  maturity : @time.Date,
  fix_calendar : @time.Calendar,
  fix_convention : @time.BusinessDayConvention,
  pay_calendar : @time.Calendar,
  pay_convention : @time.BusinessDayConvention,
  strike : Double,
  index : @inflation_index.ZeroInflationIndex,
  observation_lag : @time.Period,
  observation_interpolation~ : @inflation_index.InterpolationType = @inflation_index.Flat,
) -> Self raise @base.QlError {
  {
    base: CPICapFloorBase::new(
      type_, nominal, start_date, base_cpi, maturity, fix_calendar, fix_convention,
      pay_calendar, pay_convention, strike, index, observation_lag, observation_interpolation,
    ),
  }
}

///|
pub fn CPICapFloor::type_(self : Self) -> @valuation.OptionType {
  self.base.type_
}

///|
pub fn CPICapFloor::nominal(self : Self) -> Double {
  self.base.nominal_
}

///|
pub fn CPICapFloor::strike(self : Self) -> Double {
  self.base.strike_
}

///|
pub fn CPICapFloor::fixingDate(self : Self) -> @time.Date raise @base.QlError {
  self.base.fix_calendar_.adjust(
    self.base.maturity_.sub_period(self.base.observation_lag_),
    convention=self.base.fix_convention_,
  )
}

///|
pub fn CPICapFloor::payDate(self : Self) -> @time.Date raise @base.QlError {
  self.base.pay_calendar_.adjust(
    self.base.maturity_,
    convention=self.base.pay_convention_,
  )
}

///|
pub fn CPICapFloor::index(self : Self) -> @inflation_index.ZeroInflationIndex {
  self.base.index_
}

///|
pub fn CPICapFloor::observationLag(self : Self) -> @time.Period {
  self.base.observation_lag_.copy()
}

///|
pub fn CPICapFloor::isExpired(self : Self) -> Bool raise @base.QlError {
  let evaluation_date = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  evaluation_date > self.base.maturity_
}

///|
pub fn CPICapFloor::setupArguments(
  self : Self,
  arguments : CPICapFloorArguments,
) -> Unit raise @base.QlError {
  arguments.type_ = Some(self.base.type_)
  arguments.nominal = self.base.nominal_
  arguments.start_date = self.base.start_date_
  arguments.base_cpi = self.base.base_cpi_
  arguments.maturity = self.base.maturity_
  arguments.fix_calendar = self.base.fix_calendar_
  arguments.fix_convention = self.base.fix_convention_
  arguments.pay_calendar = self.base.pay_calendar_
  arguments.pay_convention = self.base.pay_convention_
  arguments.fix_date = self.fixingDate()
  arguments.pay_date = self.payDate()
  arguments.strike = self.base.strike_
  arguments.index = Some(self.base.index_)
  arguments.observation_lag = Some(self.base.observation_lag_.copy())
  arguments.observation_interpolation = self.base.observation_interpolation_
}

///|
pub impl @observe.Observable for CPICapFloor with fn node(self) {
  self.base.instrument_.node()
}

///|
pub impl CPICapFloorInstrument for CPICapFloor with fn cpi_cap_floor_base(self) {
  self.base
}

///|
pub impl @valuation.Instrument for CPICapFloor with fn base(self) {
  self.base.instrument_
}

///|
pub impl @valuation.Instrument for CPICapFloor with fn is_expired(self) raise {
  self.isExpired()
}

///|
pub impl @valuation.Instrument for CPICapFloor with fn setup_expired(self) {
  self.base.instrument_.set_results(
    @valuation.InstrumentResults::new(value=0.0, error_estimate=0.0),
  )
}

///|
pub fn CPICapFloor::set_pricing_engine(
  self : Self,
  engine : &CPICapFloorEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    CPICapFloorEngine::core(engine),
    fn(arguments) raise { self.setupArguments(arguments) },
    fn(_results) { () },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
