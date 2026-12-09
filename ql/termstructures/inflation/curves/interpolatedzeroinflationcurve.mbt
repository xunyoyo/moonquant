// Ported from QuantLib v1.44 ql/termstructures/inflation/interpolatedzeroinflationcurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2008 Chris Kenyon
// Copyright (C) 2009 StatPro Italia srl

///|
/// State for derived zero inflation curves, including the C++ protected members.
pub struct InterpolatedZeroInflationCurveBase {
  priv inflation_base_ : @inflation.InflationTermStructureBase
  priv curve : @termstructures.InterpolatedCurveBase
  priv mut dates_ : Array[@time.Date]
}

///|
/// Interpolated zero inflation rates. Collection inspectors return copies (K0033).
pub struct InterpolatedZeroInflationCurve {
  priv base_ : InterpolatedZeroInflationCurveBase
}

///|
pub type ZeroInflationCurve = InterpolatedZeroInflationCurve

///|
fn linear_zero_inflation_factory() -> @interpolations.InterpolationFactory {
  @interpolations.InterpolationFactory::with_update_flag((times, rates, update) => {
    @interpolations.Linear::interpolate(times, rates, update~)
  })
}

///|
fn InterpolatedZeroInflationCurveBase::empty(
  inflation_base_ : @inflation.InflationTermStructureBase,
  interpolator : @interpolations.InterpolationFactory?,
) -> InterpolatedZeroInflationCurveBase {
  {
    inflation_base_,
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(linear_zero_inflation_factory()),
    ),
    dates_: [],
  }
}

///|
/// Protected constructor corresponding to the C++ constructor for derived curves.
pub fn InterpolatedZeroInflationCurveBase::new(
  reference_date : @time.Date,
  base_date : @time.Date,
  frequency : @time.Frequency,
  day_counter : @time.DayCounter,
  seasonality? : &@inflation.Seasonality,
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedZeroInflationCurveBase raise @base.QlError {
  let inflation_base = @inflation.InflationTermStructureBase::with_reference_date(
    reference_date,
    base_date,
    frequency,
    day_counter~,
    seasonality?,
  )
  InterpolatedZeroInflationCurveBase::empty(inflation_base, interpolator)
}

///|
/// Returns the inflation term structure state. Protected in C++.
pub fn InterpolatedZeroInflationCurveBase::inflation_base(
  self : InterpolatedZeroInflationCurveBase,
) -> @inflation.InflationTermStructureBase {
  self.inflation_base_
}

///|
/// Returns the C++ protected interpolation state.
pub fn InterpolatedZeroInflationCurveBase::curve_base(
  self : InterpolatedZeroInflationCurveBase,
) -> @termstructures.InterpolatedCurveBase {
  self.curve
}

///|
/// Returns a copy of the C++ protected date sequence.
pub fn InterpolatedZeroInflationCurveBase::dates(
  self : InterpolatedZeroInflationCurveBase,
) -> Array[@time.Date] {
  self.dates_.copy()
}

///|
/// Replaces the C++ protected date sequence.
pub fn InterpolatedZeroInflationCurveBase::set_dates(
  self : InterpolatedZeroInflationCurveBase,
  dates : Array[@time.Date],
) -> Unit {
  self.dates_ = dates.copy()
}

///|
/// Builds a curve from dates and zero inflation rates.
pub fn InterpolatedZeroInflationCurve::new(
  reference_date : @time.Date,
  dates : Array[@time.Date],
  rates : Array[Double],
  frequency : @time.Frequency,
  day_counter : @time.DayCounter,
  seasonality? : &@inflation.Seasonality,
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedZeroInflationCurve raise @base.QlError {
  @base.ql_require(dates.length() > 0, "not enough input dates given")
  @base.ql_require(rates.length() > 0, "not enough input rates given")
  @base.ql_require(dates.length() > 1, "too few dates: {dates.length()}")
  @base.ql_require(
    rates.length() == dates.length(),
    "indices/dates count mismatch: {rates.length()} vs {dates.length()}",
  )
  for i in 1..<rates.length() {
    @base.ql_require(rates[i] > -1.0, "zero inflation data < -100 %")
  }
  let factory = match interpolator {
    Some(factory) => factory
    None => {
      @base.ql_require(
        dates.length() >= @interpolations.LINEAR_REQUIRED_POINTS,
        "not enough input dates given",
      )
      linear_zero_inflation_factory()
    }
  }
  let inflation_base = @inflation.InflationTermStructureBase::with_reference_date(
    reference_date,
    dates[0],
    frequency,
    day_counter~,
    seasonality?,
  )
  let curve = @termstructures.InterpolatedCurveBase::new(
    [],
    rates.copy(),
    factory,
  )
  let base = InterpolatedZeroInflationCurveBase::{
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
/// Returns the protected zero inflation rate using the interpolated values.
pub fn InterpolatedZeroInflationCurveBase::zero_rate_impl(
  self : InterpolatedZeroInflationCurveBase,
  time : Double,
) -> Double raise @base.QlError {
  self.curve.interpolation().call(time, allow_extrapolation=true)
}

///|
pub impl @observe.Observable for InterpolatedZeroInflationCurve with fn node(
  self,
) {
  self.base_.inflation_base_.term_structure().node
}

///|
pub impl @curvebase.TermStructure for InterpolatedZeroInflationCurve with fn publish_self(
  self,
) {
  @inflation.publish_inflation_term_structure(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedZeroInflationCurve with fn base(
  self,
) {
  self.base_.inflation_base_.term_structure()
}

///|
pub impl @curvebase.TermStructure for InterpolatedZeroInflationCurve with fn max_date(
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
pub impl @inflation.InflationTermStructure for InterpolatedZeroInflationCurve with fn inflation_base(
  self,
) {
  self.base_.inflation_base_
}

///|
pub impl @inflation.ZeroInflationTermStructure for InterpolatedZeroInflationCurve with fn zero_rate_impl(
  self,
  time,
) raise @base.QlError {
  self.base_.zero_rate_impl(time)
}

///|
pub fn InterpolatedZeroInflationCurve::dates(
  self : InterpolatedZeroInflationCurve,
) -> Array[@time.Date] {
  self.base_.dates()
}

///|
pub fn InterpolatedZeroInflationCurve::times(
  self : InterpolatedZeroInflationCurve,
) -> Array[Double] {
  self.base_.curve.times().copy()
}

///|
pub fn InterpolatedZeroInflationCurve::data(
  self : InterpolatedZeroInflationCurve,
) -> Array[Double] {
  self.base_.curve.data().copy()
}

///|
pub fn InterpolatedZeroInflationCurve::rates(
  self : InterpolatedZeroInflationCurve,
) -> Array[Double] {
  self.data()
}

///|
pub fn InterpolatedZeroInflationCurve::nodes(
  self : InterpolatedZeroInflationCurve,
) -> Array[(@time.Date, Double)] {
  let dates = self.base_.dates_
  let data = self.base_.curve.data()
  Array::makei(dates.length(), index => (dates[index], data[index]))
}
