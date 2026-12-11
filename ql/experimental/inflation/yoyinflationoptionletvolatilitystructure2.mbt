// Ported from QuantLib v1.44 ql/experimental/inflation/yoyinflationoptionletvolatilitystructure2.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon

///|
/// Interpolated YoY optionlet volatility curve with a flat strike dimension.
pub struct InterpolatedYoYOptionletVolatilityCurveBase {
  priv yoy_base_ : @inflation_volatility.YoYOptionletVolatilitySurfaceBase
  priv curve_ : @termstructures.InterpolatedCurveBase
  priv mut dates_ : Array[@time.Date]
  priv mut nodes_ : Array[(@time.Date, Double)]
  priv mut min_strike_ : Double
  priv mut max_strike_ : Double
}

///|
/// Bootstrap inspectors may trigger calculation in a derived piecewise curve.
pub(open) trait InterpolatedYoYOptionletVolatilityCurve: @inflation_volatility.YoYOptionletVolatilitySurface {
  fn curve_base(Self) -> InterpolatedYoYOptionletVolatilityCurveBase
  fn times(Self) -> Array[Double] raise @base.QlError = _
  fn dates(Self) -> Array[@time.Date] raise @base.QlError = _
  fn data(Self) -> Array[Double] raise @base.QlError = _
  fn nodes(Self) -> Array[(@time.Date, Double)] raise @base.QlError = _
}

///|
impl InterpolatedYoYOptionletVolatilityCurve with fn times(self) raise @base.QlError {
  self.curve_base().times()
}

///|
impl InterpolatedYoYOptionletVolatilityCurve with fn dates(self) raise @base.QlError {
  self.curve_base().dates()
}

///|
impl InterpolatedYoYOptionletVolatilityCurve with fn data(self) raise @base.QlError {
  self.curve_base().data()
}

///|
impl InterpolatedYoYOptionletVolatilityCurve with fn nodes(self) raise @base.QlError {
  self.curve_base().nodes()
}

///|
pub impl InterpolatedYoYOptionletVolatilityCurve for InterpolatedYoYOptionletVolatilityCurveBase with fn curve_base(
  self,
) {
  self
}

///|
fn yoy_volatility_linear_factory() -> @interpolations.InterpolationFactory {
  @interpolations.InterpolationFactory::with_update_flag((times, values, update) => {
    @interpolations.Linear::interpolate(times, values, update~)
  })
}

///|
fn InterpolatedYoYOptionletVolatilityCurveBase::empty(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  lag : @time.Period,
  frequency : @time.Frequency,
  index_is_interpolated : Bool,
  min_strike : Double,
  max_strike : Double,
  base_volatility : Double,
  interpolator : @interpolations.InterpolationFactory,
) -> InterpolatedYoYOptionletVolatilityCurveBase raise @base.QlError {
  let yoy_base_ = @inflation_volatility.YoYOptionletVolatilitySurfaceBase::new(
    settlement_days,
    calendar,
    business_day_convention,
    day_counter,
    lag,
    frequency,
    index_is_interpolated,
    @volatility.ShiftedLognormal,
    0.0,
  )
  yoy_base_.set_base_level(base_volatility)
  {
    yoy_base_,
    curve_: @termstructures.InterpolatedCurveBase::empty(interpolator),
    dates_: [],
    nodes_: [],
    min_strike_: min_strike,
    max_strike_: max_strike,
  }
}

///|
/// Constructs a curve from date and volatility nodes.
pub fn InterpolatedYoYOptionletVolatilityCurveBase::new(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  lag : @time.Period,
  frequency : @time.Frequency,
  index_is_interpolated : Bool,
  dates : Array[@time.Date],
  volatilities : Array[Double],
  min_strike : Double,
  max_strike : Double,
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedYoYOptionletVolatilityCurveBase raise @base.QlError {
  @base.ql_require(
    dates.length() == volatilities.length(),
    "must have same number of dates and vols: " +
    dates.length().to_string() +
    " vs " +
    volatilities.length().to_string(),
  )
  @base.ql_require(
    dates.length() > 1,
    "must have at least two dates: " + dates.length().to_string(),
  )
  let factory = interpolator.unwrap_or(yoy_volatility_linear_factory())
  let result = InterpolatedYoYOptionletVolatilityCurveBase::empty(
    settlement_days, calendar, business_day_convention, day_counter, lag, frequency,
    index_is_interpolated, min_strike, max_strike, 0.0, factory,
  )
  result.dates_ = dates.copy()
  result.curve_.set_data(volatilities)
  result.curve_.set_times(
    result.dates_.map(date => {
      @curvebase.TermStructure::time_from_reference(result, date)
    }),
  )
  result.setup_interpolation()
  result.nodes_ = Array::makei(dates.length(), i => (dates[i], volatilities[i]))
  let base_date = @inflation_volatility.YoYOptionletVolatilitySurface::base_date(
    result,
  )
  let base_time = @curvebase.TermStructure::time_from_reference(
    result, base_date,
  )
  result.yoy_base_.set_base_level(
    result.curve_.interpolation().call(base_time, allow_extrapolation=true),
  )
  result
}

///|
/// Constructs the empty curve state used by piecewise derived curves.
pub fn InterpolatedYoYOptionletVolatilityCurveBase::with_base_volatility(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  lag : @time.Period,
  frequency : @time.Frequency,
  index_is_interpolated : Bool,
  min_strike : Double,
  max_strike : Double,
  base_volatility : Double,
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedYoYOptionletVolatilityCurveBase raise @base.QlError {
  InterpolatedYoYOptionletVolatilityCurveBase::empty(
    settlement_days,
    calendar,
    business_day_convention,
    day_counter,
    lag,
    frequency,
    index_is_interpolated,
    min_strike,
    max_strike,
    base_volatility,
    interpolator.unwrap_or(yoy_volatility_linear_factory()),
  )
}

///|
pub fn InterpolatedYoYOptionletVolatilityCurveBase::times(
  self : InterpolatedYoYOptionletVolatilityCurveBase,
) -> Array[Double] {
  self.curve_.times().copy()
}

///|
pub fn InterpolatedYoYOptionletVolatilityCurveBase::data(
  self : InterpolatedYoYOptionletVolatilityCurveBase,
) -> Array[Double] {
  self.curve_.data().copy()
}

///|
pub fn InterpolatedYoYOptionletVolatilityCurveBase::dates(
  self : InterpolatedYoYOptionletVolatilityCurveBase,
) -> Array[@time.Date] {
  self.dates_.copy()
}

///|
pub fn InterpolatedYoYOptionletVolatilityCurveBase::nodes(
  self : InterpolatedYoYOptionletVolatilityCurveBase,
) -> Array[(@time.Date, Double)] {
  self.nodes_.copy()
}

///|
/// Replaces the C++ protected date nodes.
pub fn InterpolatedYoYOptionletVolatilityCurveBase::set_dates(
  self : InterpolatedYoYOptionletVolatilityCurveBase,
  dates : Array[@time.Date],
) -> Unit {
  self.dates_ = dates.copy()
}

///|
/// Replaces the C++ protected node data.
pub fn InterpolatedYoYOptionletVolatilityCurveBase::set_nodes(
  self : InterpolatedYoYOptionletVolatilityCurveBase,
  nodes : Array[(@time.Date, Double)],
) -> Unit {
  self.nodes_ = nodes.copy()
}

///|
/// Sets the strike range for a derived bootstrap curve.
pub fn InterpolatedYoYOptionletVolatilityCurveBase::set_strikes(
  self : InterpolatedYoYOptionletVolatilityCurveBase,
  min_strike : Double,
  max_strike : Double,
) -> Unit {
  self.min_strike_ = min_strike
  self.max_strike_ = max_strike
}

///|
/// Replaces the C++ protected curve times.
pub fn InterpolatedYoYOptionletVolatilityCurveBase::set_times(
  self : InterpolatedYoYOptionletVolatilityCurveBase,
  times : Array[Double],
) -> Unit {
  self.curve_.set_times(times)
}

///|
/// Replaces the C++ protected volatility data.
pub fn InterpolatedYoYOptionletVolatilityCurveBase::set_data(
  self : InterpolatedYoYOptionletVolatilityCurveBase,
  data : Array[Double],
) -> Unit {
  self.curve_.set_data(data)
}

///|
/// Returns the C++ protected interpolation state.
pub fn InterpolatedYoYOptionletVolatilityCurveBase::interpolation(
  self : InterpolatedYoYOptionletVolatilityCurveBase,
) -> @interpolations.Interpolation {
  self.curve_.interpolation()
}

///|
/// Installs the interpolation for the pillars currently being bootstrapped.
pub fn InterpolatedYoYOptionletVolatilityCurveBase::set_interpolation(
  self : InterpolatedYoYOptionletVolatilityCurveBase,
  interpolation : @interpolations.Interpolation,
) -> Unit {
  self.curve_.set_interpolation(interpolation)
}

///|
/// Rebuilds the C++ protected interpolator from curve data.
pub fn InterpolatedYoYOptionletVolatilityCurveBase::setup_interpolation(
  self : InterpolatedYoYOptionletVolatilityCurveBase,
) -> Unit raise @base.QlError {
  self.curve_.setup_interpolation()
  self.curve_.interpolation().update()
}

///|
/// Recalculates times for the C++ protected date nodes.
pub fn InterpolatedYoYOptionletVolatilityCurveBase::setup_times(
  self : InterpolatedYoYOptionletVolatilityCurveBase,
  dates : Array[@time.Date],
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
) -> Unit raise @base.QlError {
  self.curve_.setup_times(dates, reference_date, day_counter)
}

///|
pub impl @observe.Observable for InterpolatedYoYOptionletVolatilityCurveBase with fn node(
  self,
) {
  self.yoy_base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for InterpolatedYoYOptionletVolatilityCurveBase with fn base(
  self,
) {
  self.yoy_base_.volatility_base().term_structure()
}

///|
pub fn InterpolatedYoYOptionletVolatilityCurveBase::max_date_checked(
  self : InterpolatedYoYOptionletVolatilityCurveBase,
) -> @time.Date raise @base.QlError {
  let years = self.interpolation().x_max().ceil().to_int()
  @volatility.VolatilityTermStructure::option_date_from_tenor(
    self,
    @time.Period::new(years, @time.Years),
  )
}

///|
pub impl @curvebase.TermStructure for InterpolatedYoYOptionletVolatilityCurveBase with fn max_date(
  self,
) {
  // K0059: maxDate() requires an initialized interpolation for xMax().
  self.max_date_checked() catch {
    error => abort(error.message())
  }
}

///|
pub impl @curvebase.TermStructure for InterpolatedYoYOptionletVolatilityCurveBase with fn max_time(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::time_from_reference(self, self.max_date_checked())
}

///|
pub impl @volatility.VolatilityTermStructure for InterpolatedYoYOptionletVolatilityCurveBase with fn volatility_base(
  self,
) {
  self.yoy_base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for InterpolatedYoYOptionletVolatilityCurveBase with fn min_strike(
  self,
) {
  self.min_strike_
}

///|
pub impl @volatility.VolatilityTermStructure for InterpolatedYoYOptionletVolatilityCurveBase with fn max_strike(
  self,
) {
  self.max_strike_
}

///|
pub impl @inflation_volatility.YoYOptionletVolatilitySurface for InterpolatedYoYOptionletVolatilityCurveBase with fn yoy_base(
  self,
) {
  self.yoy_base_
}

///|
pub impl @inflation_volatility.YoYOptionletVolatilitySurface for InterpolatedYoYOptionletVolatilityCurveBase with fn volatility_impl(
  self,
  time,
  _strike,
) raise @base.QlError {
  self.interpolation().call(time)
}
