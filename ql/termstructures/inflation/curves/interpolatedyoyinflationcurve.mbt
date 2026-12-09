// Ported from QuantLib v1.44 ql/termstructures/inflation/interpolatedyoyinflationcurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2008, 2009 Chris Kenyon
// Copyright (C) 2009 StatPro Italia srl

///|
/// State for derived YoY inflation curves, including the C++ protected members.
pub struct InterpolatedYoYInflationCurveBase {
  priv inflation_base_ : @inflation.InflationTermStructureBase
  priv curve : @termstructures.InterpolatedCurveBase
  priv mut dates_ : Array[@time.Date]
}

///|
/// Interpolated year-on-year rates. Collection inspectors return copies (K0033).
pub struct InterpolatedYoYInflationCurve {
  priv base_ : InterpolatedYoYInflationCurveBase
}

///|
pub type YoYInflationCurve = InterpolatedYoYInflationCurve

///|
fn linear_yoy_factory() -> @interpolations.InterpolationFactory {
  @interpolations.InterpolationFactory::with_update_flag((times, rates, update) => {
    @interpolations.Linear::interpolate(times, rates, update~)
  })
}

///|
fn InterpolatedYoYInflationCurveBase::empty(
  inflation_base_ : @inflation.InflationTermStructureBase,
  interpolator : @interpolations.InterpolationFactory?,
) -> InterpolatedYoYInflationCurveBase {
  {
    inflation_base_,
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(linear_yoy_factory()),
    ),
    dates_: [],
  }
}

///|
/// Protected constructor corresponding to the C++ constructor for derived curves.
pub fn InterpolatedYoYInflationCurveBase::new(
  reference_date : @time.Date,
  base_date : @time.Date,
  base_yoy_rate : Double,
  frequency : @time.Frequency,
  day_counter : @time.DayCounter,
  seasonality? : &@inflation.Seasonality,
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedYoYInflationCurveBase raise @base.QlError {
  let inflation_base = @inflation.InflationTermStructureBase::with_reference_date(
    reference_date,
    base_date,
    frequency,
    day_counter~,
    seasonality?,
    base_rate=base_yoy_rate,
  )
  InterpolatedYoYInflationCurveBase::empty(inflation_base, interpolator)
}

///|
/// Returns the inflation term structure state. Protected in C++.
pub fn InterpolatedYoYInflationCurveBase::inflation_base(
  self : InterpolatedYoYInflationCurveBase,
) -> @inflation.InflationTermStructureBase {
  self.inflation_base_
}

///|
/// Returns the C++ protected interpolation state.
pub fn InterpolatedYoYInflationCurveBase::curve_base(
  self : InterpolatedYoYInflationCurveBase,
) -> @termstructures.InterpolatedCurveBase {
  self.curve
}

///|
/// Returns a copy of the C++ protected date sequence.
pub fn InterpolatedYoYInflationCurveBase::dates(
  self : InterpolatedYoYInflationCurveBase,
) -> Array[@time.Date] {
  self.dates_.copy()
}

///|
/// Replaces the C++ protected date sequence.
pub fn InterpolatedYoYInflationCurveBase::set_dates(
  self : InterpolatedYoYInflationCurveBase,
  dates : Array[@time.Date],
) -> Unit {
  self.dates_ = dates.copy()
}

///|
/// Builds a curve from dates and year-on-year rates.
pub fn InterpolatedYoYInflationCurve::new(
  reference_date : @time.Date,
  dates : Array[@time.Date],
  rates : Array[Double],
  frequency : @time.Frequency,
  day_counter : @time.DayCounter,
  seasonality? : &@inflation.Seasonality,
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedYoYInflationCurve raise @base.QlError {
  @base.ql_require(dates.length() > 0, "not enough input dates given")
  @base.ql_require(rates.length() > 0, "not enough input rates given")
  @base.ql_require(dates.length() > 1, "too few dates: {dates.length()}")
  @base.ql_require(
    rates.length() == dates.length(),
    "indices/dates count mismatch: {rates.length()} vs {dates.length()}",
  )
  for i in 1..<rates.length() {
    @base.ql_require(rates[i] > -1.0, "year-on-year inflation data < -100 %")
  }
  let factory = match interpolator {
    Some(factory) => factory
    None => {
      @base.ql_require(
        dates.length() >= @interpolations.LINEAR_REQUIRED_POINTS,
        "not enough input dates given",
      )
      linear_yoy_factory()
    }
  }
  let inflation_base = @inflation.InflationTermStructureBase::with_reference_date(
    reference_date,
    dates[0],
    frequency,
    day_counter~,
    seasonality?,
    base_rate=rates[0],
  )
  let curve = @termstructures.InterpolatedCurveBase::new(
    [],
    rates.copy(),
    factory,
  )
  let base = InterpolatedYoYInflationCurveBase::{
    inflation_base_: inflation_base,
    curve,
    dates_: dates.copy(),
  }
  curve.setup_times(base.dates_, reference_date, day_counter)
  curve.setup_interpolation()
  curve.interpolation().update()
  { base_: base, }
}

///|
pub fn InterpolatedYoYInflationCurveBase::yoy_rate_impl(
  self : InterpolatedYoYInflationCurveBase,
  time : Double,
) -> Double raise @base.QlError {
  self.curve.interpolation().call(time, allow_extrapolation=true)
}

///|
pub impl @observe.Observable for InterpolatedYoYInflationCurve with fn node(
  self,
) {
  self.base_.inflation_base_.term_structure().node
}

///|
pub impl @curvebase.TermStructure for InterpolatedYoYInflationCurve with fn publish_self(
  self,
) {
  @inflation.publish_inflation_term_structure(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedYoYInflationCurve with fn base(
  self,
) {
  self.base_.inflation_base_.term_structure()
}

///|
pub impl @curvebase.TermStructure for InterpolatedYoYInflationCurve with fn max_date(
  self,
) {
  let max_date = self.base_.curve.max_date()
  if @base.is_null(max_date) {
    self.base_.dates_[self.base_.dates_.length() - 1]
  } else {
    max_date
  }
}

///|
pub impl @inflation.InflationTermStructure for InterpolatedYoYInflationCurve with fn inflation_base(
  self,
) {
  self.base_.inflation_base_
}

///|
pub impl @inflation.YoYInflationTermStructure for InterpolatedYoYInflationCurve with fn yoy_rate_impl(
  self,
  time,
) raise @base.QlError {
  self.base_.yoy_rate_impl(time)
}

///|
pub fn InterpolatedYoYInflationCurve::dates(
  self : InterpolatedYoYInflationCurve,
) -> Array[@time.Date] {
  self.base_.dates()
}

///|
pub fn InterpolatedYoYInflationCurve::times(
  self : InterpolatedYoYInflationCurve,
) -> Array[Double] {
  self.base_.curve.times().copy()
}

///|
pub fn InterpolatedYoYInflationCurve::data(
  self : InterpolatedYoYInflationCurve,
) -> Array[Double] {
  self.base_.curve.data().copy()
}

///|
pub fn InterpolatedYoYInflationCurve::rates(
  self : InterpolatedYoYInflationCurve,
) -> Array[Double] {
  self.data()
}

///|
pub fn InterpolatedYoYInflationCurve::nodes(
  self : InterpolatedYoYInflationCurve,
) -> Array[(@time.Date, Double)] {
  let dates = self.base_.dates_
  let data = self.base_.curve.data()
  Array::makei(dates.length(), index => (dates[index], data[index]))
}
