// Ported from QuantLib v1.44 ql/termstructures/volatility/inflation/cpivolatilitystructure.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/inflation/cpivolatilitystructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009, 2011 Chris Kenyon

///|
/// Shared state for CPI volatility surfaces.
pub struct CPIVolatilitySurfaceBase {
  volatility_base : @volatility.VolatilityTermStructureBase
  mut base_level_ : Double
  observation_lag_ : @time.Period
  frequency_ : @time.Frequency
  index_is_interpolated_ : Bool
}

///|
/// Constructs a CPI surface base. The underlying volatility term structure
/// uses the supplied settlement convention and calendar.
pub fn CPIVolatilitySurfaceBase::new(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  observation_lag : @time.Period,
  frequency : @time.Frequency,
  index_is_interpolated : Bool,
) -> CPIVolatilitySurfaceBase raise @base.QlError {
  {
    volatility_base: @volatility.VolatilityTermStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      business_day_convention,
      day_counter~,
    ),
    base_level_: @base.null(),
    observation_lag_: observation_lag,
    frequency_: frequency,
    index_is_interpolated_: index_is_interpolated,
  }
}

///|
/// Returns the shared volatility term-structure state.
pub fn CPIVolatilitySurfaceBase::volatility_base(
  self : CPIVolatilitySurfaceBase,
) -> @volatility.VolatilityTermStructureBase {
  self.volatility_base
}

///|
/// Returns the base volatility used by bootstrapping.
pub fn CPIVolatilitySurfaceBase::base_level(
  self : CPIVolatilitySurfaceBase,
) -> Double raise @base.QlError {
  @base.ql_require(
    !@base.is_null(self.base_level_),
    "Base volatility, for baseDate(), not set.",
  )
  self.base_level_
}

///|
/// Sets the base volatility. This is protected in the C++ base class.
pub fn CPIVolatilitySurfaceBase::set_base_level(
  self : CPIVolatilitySurfaceBase,
  volatility : Double,
) -> Unit {
  self.base_level_ = volatility
}

///|
/// Returns the observation lag.
pub fn CPIVolatilitySurfaceBase::observation_lag(
  self : CPIVolatilitySurfaceBase,
) -> @time.Period {
  self.observation_lag_
}

///|
/// Returns the inflation frequency.
pub fn CPIVolatilitySurfaceBase::frequency(
  self : CPIVolatilitySurfaceBase,
) -> @time.Frequency {
  self.frequency_
}

///|
/// Returns whether the underlying CPI index is interpolated.
pub fn CPIVolatilitySurfaceBase::index_is_interpolated(
  self : CPIVolatilitySurfaceBase,
) -> Bool {
  self.index_is_interpolated_
}

///|
/// Checks date/time and strike limits. These helpers are protected in C++.
pub fn CPIVolatilitySurfaceBase::check_range_date(
  self : CPIVolatilitySurfaceBase,
  structure : &@volatility.VolatilityTermStructure,
  base_date : @time.Date,
  date : @time.Date,
  strike : Double,
  extrapolate : Bool,
) -> Unit raise @base.QlError {
  @base.ql_require(date >= base_date, "date is before base date")
  let term_structure = self.volatility_base.term_structure()
  @base.ql_require(
    extrapolate ||
    term_structure.allows_extrapolation() ||
    date <= @curvebase.TermStructure::max_date(structure),
    "date is past max curve date",
  )
  self.volatility_base.check_strike(structure, strike, extrapolate)
}

///|
pub fn CPIVolatilitySurfaceBase::check_range_time(
  self : CPIVolatilitySurfaceBase,
  structure : &@volatility.VolatilityTermStructure,
  base_date : @time.Date,
  time : Double,
  strike : Double,
  extrapolate : Bool,
) -> Unit raise @base.QlError {
  @base.ql_require(
    time >= @curvebase.TermStructure::time_from_reference(structure, base_date),
    "time is before base date",
  )
  let term_structure = self.volatility_base.term_structure()
  @base.ql_require(
    extrapolate ||
    term_structure.allows_extrapolation() ||
    time <= @curvebase.TermStructure::max_time(structure),
    "time is past max curve time",
  )
  self.volatility_base.check_strike(structure, strike, extrapolate)
}

///|
/// CPI volatility surface interface. `volatility_impl` is the protected
/// calculation hook from the C++ base class.
pub(open) trait CPIVolatilitySurface: @volatility.VolatilityTermStructure {
  fn cpi_base(Self) -> CPIVolatilitySurfaceBase
  fn volatility_impl(Self, Double, Double) -> Double raise @base.QlError
  fn check_range_date(Self, @time.Date, Double, Bool) -> Unit raise @base.QlError = _
  fn check_range_time(Self, Double, Double, Bool) -> Unit raise @base.QlError = _
  fn volatility(
    Self,
    @time.Date,
    Double,
    obs_lag? : @time.Period,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn volatility_tenor(
    Self,
    @time.Period,
    Double,
    obs_lag? : @time.Period,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn volatility_time(Self, Double, Double) -> Double raise @base.QlError = _
  fn total_variance(
    Self,
    @time.Date,
    Double,
    obs_lag? : @time.Period,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn total_variance_tenor(
    Self,
    @time.Period,
    Double,
    obs_lag? : @time.Period,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn observation_lag(Self) -> @time.Period = _
  fn frequency(Self) -> @time.Frequency = _
  fn index_is_interpolated(Self) -> Bool = _
  fn base_date(Self) -> @time.Date raise @base.QlError = _
  fn time_from_base(Self, @time.Date, obs_lag? : @time.Period) -> Double raise @base.QlError = _
  fn base_level(Self) -> Double raise @base.QlError = _
}

///|

///|
impl CPIVolatilitySurface with fn check_range_date(
  self,
  date,
  strike,
  extrapolate,
) raise @base.QlError {
  self
  .cpi_base()
  .check_range_date(self, self.base_date(), date, strike, extrapolate)
}

///|
impl CPIVolatilitySurface with fn check_range_time(
  self,
  time,
  strike,
  extrapolate,
) raise @base.QlError {
  self
  .cpi_base()
  .check_range_time(self, self.base_date(), time, strike, extrapolate)
}

///|
impl CPIVolatilitySurface with fn volatility(
  self,
  maturity_date,
  strike,
  obs_lag?,
  extrapolate?,
) raise @base.QlError {
  let lag = obs_lag.unwrap_or(@time.Period::new(-1, @time.Days))
  let lag = if lag == @time.Period::new(-1, @time.Days) {
    self.observation_lag()
  } else {
    lag
  }
  let adjusted_date = maturity_date.sub_period(lag)
  let use_date = if self.index_is_interpolated() {
    adjusted_date
  } else {
    @inflation_term.inflation_period(adjusted_date, self.frequency()).0
  }
  self.check_range_date(use_date, strike, extrapolate.unwrap_or(false))
  self.volatility_impl(self.time_from_reference(use_date), strike)
}

///|
impl CPIVolatilitySurface with fn volatility_tenor(
  self,
  tenor,
  strike,
  obs_lag?,
  extrapolate?,
) raise @base.QlError {
  self.volatility(
    @volatility.VolatilityTermStructure::option_date_from_tenor(self, tenor),
    strike,
    obs_lag?,
    extrapolate?,
  )
}

///|
impl CPIVolatilitySurface with fn volatility_time(self, time, strike) raise @base.QlError {
  self.volatility_impl(time, strike)
}

///|
impl CPIVolatilitySurface with fn total_variance(
  self,
  date,
  strike,
  obs_lag?,
  extrapolate?,
) raise @base.QlError {
  let volatility = self.volatility(date, strike, obs_lag?, extrapolate?)
  let time = self.time_from_base(date, obs_lag?)
  volatility * volatility * time
}

///|
impl CPIVolatilitySurface with fn total_variance_tenor(
  self,
  tenor,
  strike,
  obs_lag?,
  extrapolate?,
) raise @base.QlError {
  self.total_variance(
    @volatility.VolatilityTermStructure::option_date_from_tenor(self, tenor),
    strike,
    obs_lag?,
    extrapolate?,
  )
}

///|
impl CPIVolatilitySurface with fn observation_lag(self) {
  self.cpi_base().observation_lag()
}

///|
impl CPIVolatilitySurface with fn frequency(self) {
  self.cpi_base().frequency()
}

///|
impl CPIVolatilitySurface with fn index_is_interpolated(self) {
  self.cpi_base().index_is_interpolated()
}

///|
impl CPIVolatilitySurface with fn base_date(self) raise @base.QlError {
  let reference_date = self.reference_date()
  let observation_date = reference_date.sub_period(self.observation_lag())
  if self.index_is_interpolated() {
    observation_date
  } else {
    @inflation_term.inflation_period(observation_date, self.frequency()).0
  }
}

///|
impl CPIVolatilitySurface with fn time_from_base(self, date, obs_lag?) raise @base.QlError {
  let lag = obs_lag.unwrap_or(@time.Period::new(-1, @time.Days))
  let lag = if lag == @time.Period::new(-1, @time.Days) {
    self.observation_lag()
  } else {
    lag
  }
  let adjusted_date = date.sub_period(lag)
  let use_date = if self.index_is_interpolated() {
    adjusted_date
  } else {
    @inflation_term.inflation_period(adjusted_date, self.frequency()).0
  }
  self.day_counter().year_fraction(self.base_date(), use_date)
}

///|
impl CPIVolatilitySurface with fn base_level(self) raise @base.QlError {
  self.cpi_base().base_level()
}
