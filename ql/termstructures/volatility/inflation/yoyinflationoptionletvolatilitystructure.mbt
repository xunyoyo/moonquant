// Ported from QuantLib v1.44 ql/termstructures/volatility/inflation/yoyinflationoptionletvolatilitystructure.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/inflation/yoyinflationoptionletvolatilitystructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon

///|
/// Shared state for YoY optionlet volatility surfaces.
pub struct YoYOptionletVolatilitySurfaceBase {
  cpi_base : CPIVolatilitySurfaceBase
  volatility_type_ : @volatility.VolatilityType
  displacement_ : Double
}

///|
/// Constructs a YoY optionlet surface base.
pub fn YoYOptionletVolatilitySurfaceBase::new(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  observation_lag : @time.Period,
  frequency : @time.Frequency,
  index_is_interpolated : Bool,
  volatility_type : @volatility.VolatilityType,
  displacement : Double,
) -> YoYOptionletVolatilitySurfaceBase raise @base.QlError {
  @base.ql_require(
    @math.close_enough(displacement, 0.0) ||
    @math.close_enough(displacement, 1.0),
    "YoYOptionletVolatilitySurface: displacement ({displacement}) must be 0 or 1",
  )
  {
    cpi_base: CPIVolatilitySurfaceBase::new(
      settlement_days, calendar, business_day_convention, day_counter, observation_lag,
      frequency, index_is_interpolated,
    ),
    volatility_type_: volatility_type,
    displacement_: displacement,
  }
}

///|
pub fn YoYOptionletVolatilitySurfaceBase::volatility_base(
  self : YoYOptionletVolatilitySurfaceBase,
) -> @volatility.VolatilityTermStructureBase {
  self.cpi_base.volatility_base()
}

///|
pub fn YoYOptionletVolatilitySurfaceBase::set_base_level(
  self : YoYOptionletVolatilitySurfaceBase,
  volatility : Double,
) -> Unit {
  self.cpi_base.set_base_level(volatility)
}

///|
pub fn YoYOptionletVolatilitySurfaceBase::base_level(
  self : YoYOptionletVolatilitySurfaceBase,
) -> Double raise @base.QlError {
  self.cpi_base.base_level()
}

///|
pub fn YoYOptionletVolatilitySurfaceBase::observation_lag(
  self : YoYOptionletVolatilitySurfaceBase,
) -> @time.Period {
  self.cpi_base.observation_lag()
}

///|
pub fn YoYOptionletVolatilitySurfaceBase::frequency(
  self : YoYOptionletVolatilitySurfaceBase,
) -> @time.Frequency {
  self.cpi_base.frequency()
}

///|
pub fn YoYOptionletVolatilitySurfaceBase::index_is_interpolated(
  self : YoYOptionletVolatilitySurfaceBase,
) -> Bool {
  self.cpi_base.index_is_interpolated()
}

///|
pub fn YoYOptionletVolatilitySurfaceBase::volatility_type(
  self : YoYOptionletVolatilitySurfaceBase,
) -> @volatility.VolatilityType {
  self.volatility_type_
}

///|
pub fn YoYOptionletVolatilitySurfaceBase::displacement(
  self : YoYOptionletVolatilitySurfaceBase,
) -> Double {
  self.displacement_
}

///|
/// YoY volatility surface interface. `volatility_impl` and range checks are
/// protected hooks from the C++ base class.
pub(open) trait YoYOptionletVolatilitySurface: @volatility.VolatilityTermStructure {
  fn yoy_base(Self) -> YoYOptionletVolatilitySurfaceBase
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
  fn volatility_type(Self) -> @volatility.VolatilityType = _
  fn displacement(Self) -> Double = _
  fn observation_lag(Self) -> @time.Period = _
  fn frequency(Self) -> @time.Frequency = _
  fn index_is_interpolated(Self) -> Bool = _
  fn base_date(Self) -> @time.Date raise @base.QlError = _
  fn time_from_base(Self, @time.Date, obs_lag? : @time.Period) -> Double raise @base.QlError = _
  fn base_level(Self) -> Double raise @base.QlError = _
}

///|
let yoy_optionlet_volatility_surface_slot : Ref[&YoYOptionletVolatilitySurface?] = Ref(
  None,
)

///|
pub fn publish_yoy_optionlet_volatility_surface(
  surface : &YoYOptionletVolatilitySurface,
) -> Unit {
  yoy_optionlet_volatility_surface_slot.val = Some(surface)
}

///|
pub fn as_yoy_optionlet_volatility_surface(
  structure : &@curvebase.TermStructure,
) -> &YoYOptionletVolatilitySurface? {
  yoy_optionlet_volatility_surface_slot.val = None
  @curvebase.TermStructure::publish_self(structure)
  let result = yoy_optionlet_volatility_surface_slot.val
  yoy_optionlet_volatility_surface_slot.val = None
  result
}

///|

///|
impl YoYOptionletVolatilitySurface with fn check_range_date(
  self,
  date,
  strike,
  extrapolate,
) raise @base.QlError {
  self.yoy_base().cpi_base.check_range_date(
    self,
    self.base_date(),
    date,
    strike,
    extrapolate,
  )
}

///|
impl YoYOptionletVolatilitySurface with fn check_range_time(
  self,
  time,
  strike,
  extrapolate,
) raise @base.QlError {
  self.yoy_base().cpi_base.check_range_time(
    self,
    self.base_date(),
    time,
    strike,
    extrapolate,
  )
}

///|
impl YoYOptionletVolatilitySurface with fn volatility(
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
  self.yoy_base().cpi_base.check_range_date(
    self,
    self.base_date(),
    use_date,
    strike,
    extrapolate.unwrap_or(false),
  )
  self.volatility_impl(self.time_from_reference(use_date), strike)
}

///|
impl YoYOptionletVolatilitySurface with fn volatility_tenor(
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
impl YoYOptionletVolatilitySurface with fn volatility_time(self, time, strike) raise @base.QlError {
  self.volatility_impl(time, strike)
}

///|
impl YoYOptionletVolatilitySurface with fn total_variance(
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
impl YoYOptionletVolatilitySurface with fn total_variance_tenor(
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
impl YoYOptionletVolatilitySurface with fn volatility_type(self) {
  self.yoy_base().volatility_type()
}

///|
impl YoYOptionletVolatilitySurface with fn displacement(self) {
  self.yoy_base().displacement()
}

///|
impl YoYOptionletVolatilitySurface with fn observation_lag(self) {
  self.yoy_base().observation_lag()
}

///|
impl YoYOptionletVolatilitySurface with fn frequency(self) {
  self.yoy_base().frequency()
}

///|
impl YoYOptionletVolatilitySurface with fn index_is_interpolated(self) {
  self.yoy_base().index_is_interpolated()
}

///|
impl YoYOptionletVolatilitySurface with fn base_date(self) raise @base.QlError {
  let observation_date = self
    .reference_date()
    .sub_period(self.observation_lag())
  if self.index_is_interpolated() {
    observation_date
  } else {
    @inflation_term.inflation_period(observation_date, self.frequency()).0
  }
}

///|
impl YoYOptionletVolatilitySurface with fn time_from_base(self, date, obs_lag?) raise @base.QlError {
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
  @curvebase.TermStructure::day_counter(self).year_fraction(
    self.base_date(),
    use_date,
  )
}

///|
impl YoYOptionletVolatilitySurface with fn base_level(self) raise @base.QlError {
  self.yoy_base().base_level()
}

///|
/// Constant YoY optionlet volatility with no time or strike dependence.
pub struct ConstantYoYOptionletVolatility {
  base_ : YoYOptionletVolatilitySurfaceBase
  volatility_ : @observe.Handle[&@quotes.Quote]
  min_strike_ : Double
  max_strike_ : Double
}

///|
fn ConstantYoYOptionletVolatility::from_quote(
  base : YoYOptionletVolatilitySurfaceBase,
  volatility : @observe.Handle[&@quotes.Quote],
  min_strike : Double,
  max_strike : Double,
) -> ConstantYoYOptionletVolatility raise @base.QlError {
  base.volatility_base().term_structure().node.register_with(
    @observe.Observable::node(volatility),
  )
  {
    base_: base,
    volatility_: volatility,
    min_strike_: min_strike,
    max_strike_: max_strike,
  }
}

///|
/// Creates a constant YoY surface using a scalar quote.
pub fn ConstantYoYOptionletVolatility::new(
  volatility : Double,
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  observation_lag : @time.Period,
  frequency : @time.Frequency,
  index_is_interpolated : Bool,
  min_strike~ : Double = -1.0,
  max_strike~ : Double = 100.0,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  displacement~ : Double = 0.0,
) -> ConstantYoYOptionletVolatility raise @base.QlError {
  ConstantYoYOptionletVolatility::from_quote(
    YoYOptionletVolatilitySurfaceBase::new(
      settlement_days, calendar, business_day_convention, day_counter, observation_lag,
      frequency, index_is_interpolated, volatility_type, displacement,
    ),
    @quotes.make_quote_handle(volatility),
    min_strike,
    max_strike,
  )
}

///|
/// Creates a constant YoY surface using a quote handle.
pub fn ConstantYoYOptionletVolatility::with_quote(
  volatility : @observe.Handle[&@quotes.Quote],
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  observation_lag : @time.Period,
  frequency : @time.Frequency,
  index_is_interpolated : Bool,
  min_strike~ : Double = -1.0,
  max_strike~ : Double = 100.0,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  displacement~ : Double = 0.0,
) -> ConstantYoYOptionletVolatility raise @base.QlError {
  ConstantYoYOptionletVolatility::from_quote(
    YoYOptionletVolatilitySurfaceBase::new(
      settlement_days, calendar, business_day_convention, day_counter, observation_lag,
      frequency, index_is_interpolated, volatility_type, displacement,
    ),
    volatility,
    min_strike,
    max_strike,
  )
}

///|
pub impl YoYOptionletVolatilitySurface for ConstantYoYOptionletVolatility with fn yoy_base(
  self,
) {
  self.base_
}

///|
pub impl @observe.Observable for ConstantYoYOptionletVolatility with fn node(
  self,
) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for ConstantYoYOptionletVolatility with fn base(
  self,
) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for ConstantYoYOptionletVolatility with fn max_date(
  _,
) {
  @time.Date::max_date()
}

///|
pub impl @curvebase.TermStructure for ConstantYoYOptionletVolatility with fn publish_self(
  self,
) {
  publish_yoy_optionlet_volatility_surface(self)
}

///|
pub impl @volatility.VolatilityTermStructure for ConstantYoYOptionletVolatility with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for ConstantYoYOptionletVolatility with fn min_strike(
  self,
) {
  self.min_strike_
}

///|
pub impl @volatility.VolatilityTermStructure for ConstantYoYOptionletVolatility with fn max_strike(
  self,
) {
  self.max_strike_
}

///|
pub impl YoYOptionletVolatilitySurface for ConstantYoYOptionletVolatility with fn volatility_impl(
  self,
  _,
  _,
) raise @base.QlError {
  self.volatility_.get().value()
}

///|
pub fn ConstantYoYOptionletVolatility::min_strike(
  self : ConstantYoYOptionletVolatility,
) -> Double {
  self.min_strike_
}

///|
pub fn ConstantYoYOptionletVolatility::max_strike(
  self : ConstantYoYOptionletVolatility,
) -> Double {
  self.max_strike_
}
