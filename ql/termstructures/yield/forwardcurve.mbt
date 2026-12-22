// Ported from QuantLib v1.44 ql/termstructures/yield/forwardcurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006, 2007, 2008, 2009 StatPro Italia srl
// Copyright (C) 2009, 2015 Ferdinando Ametrano
// Copyright (C) 2015 Paolo Mazzocchi

///|
/// State for derived forward curves, including the C++ protected members.
pub struct InterpolatedForwardCurveBase {
  priv zero_base_ : ZeroYieldStructureBase
  priv curve : @termstructures.InterpolatedCurveBase
  priv mut dates_ : Array[@time.Date]
}

///|
/// Defaults to backward-flat interpolation. Inspectors return copies (K0033).
pub struct InterpolatedForwardCurve {
  priv base_ : InterpolatedForwardCurveBase
}

///|
pub type ForwardCurve = InterpolatedForwardCurve

///|
fn backward_flat_factory() -> @interpolations.InterpolationFactory {
  @interpolations.InterpolationFactory::with_update_flag(
    (times, forwards, update) => {
      @interpolations.BackwardFlat::interpolate(times, forwards, update~)
    },
    kind=@interpolations.InterpolationKind::BackwardFlatKind,
  )
}

///|
fn InterpolatedForwardCurveBase::empty(
  zero_base_ : ZeroYieldStructureBase,
  interpolator : @interpolations.InterpolationFactory?,
) -> InterpolatedForwardCurveBase {
  {
    zero_base_,
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(backward_flat_factory()),
    ),
    dates_: [],
  }
}

///|
/// Protected constructor with an unset reference date in C++.
pub fn InterpolatedForwardCurveBase::new(
  day_counter? : @time.DayCounter,
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedForwardCurveBase {
  InterpolatedForwardCurveBase::empty(
    ZeroYieldStructureBase::new(day_counter?),
    interpolator,
  )
}

///|
/// Protected constructor with a fixed reference date in C++.
pub fn InterpolatedForwardCurveBase::with_reference_date(
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedForwardCurveBase raise @base.QlError {
  let zero_base = ZeroYieldStructureBase::with_reference_date(
    reference_date,
    day_counter~,
    jumps?,
    jump_dates?,
  )
  InterpolatedForwardCurveBase::empty(zero_base, interpolator)
}

///|
/// Protected constructor with a moving reference date in C++.
pub fn InterpolatedForwardCurveBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedForwardCurveBase raise @base.QlError {
  let zero_base = ZeroYieldStructureBase::with_settlement_days(
    settlement_days,
    calendar,
    day_counter~,
    jumps?,
    jump_dates?,
  )
  InterpolatedForwardCurveBase::empty(zero_base, interpolator)
}

///|
pub fn InterpolatedForwardCurveBase::zero_base(
  self : InterpolatedForwardCurveBase,
) -> ZeroYieldStructureBase {
  self.zero_base_
}

///|
/// Returns the C++ protected interpolation state.
pub fn InterpolatedForwardCurveBase::curve_base(
  self : InterpolatedForwardCurveBase,
) -> @termstructures.InterpolatedCurveBase {
  self.curve
}

///|
/// Returns a copy of the C++ protected date sequence.
pub fn InterpolatedForwardCurveBase::dates(
  self : InterpolatedForwardCurveBase,
) -> Array[@time.Date] {
  self.dates_.copy()
}

///|
/// Replaces the C++ protected date sequence.
pub fn InterpolatedForwardCurveBase::set_dates(
  self : InterpolatedForwardCurveBase,
  dates : Array[@time.Date],
) -> Unit {
  self.dates_ = dates.copy()
}

///|
/// Sets up an interpolated curve from continuously compounded forward rates.
/// An explicit interpolation factory validates its own minimum sample count.
pub fn InterpolatedForwardCurve::new(
  dates : Array[@time.Date],
  forwards : Array[Double],
  day_counter : @time.DayCounter,
  calendar? : @time.Calendar,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedForwardCurve raise @base.QlError {
  @base.ql_require(dates.length() > 0, "not enough input dates given")
  let zero_base = ZeroYieldStructureBase::with_reference_date(
    dates[0],
    calendar?,
    day_counter~,
    jumps?,
    jump_dates?,
  )
  @base.ql_require(
    forwards.length() == dates.length(),
    "dates/data count mismatch",
  )
  let curve = @termstructures.InterpolatedCurveBase::new(
    [],
    forwards,
    interpolator.unwrap_or(backward_flat_factory()),
  )
  let base = InterpolatedForwardCurveBase::{
    zero_base_: zero_base,
    curve,
    dates_: dates.copy(),
  }
  curve.setup_times(base.dates_, dates[0], day_counter)
  curve.setup_interpolation()
  curve.interpolation().update()
  { base_: base, }
}

///|
pub fn InterpolatedForwardCurve::with_calendar_interpolator(
  dates : Array[@time.Date],
  forwards : Array[Double],
  day_counter : @time.DayCounter,
  calendar : @time.Calendar,
  interpolator : @interpolations.InterpolationFactory,
) -> InterpolatedForwardCurve raise @base.QlError {
  InterpolatedForwardCurve::new(
    dates,
    forwards,
    day_counter,
    calendar~,
    interpolator~,
  )
}

///|
pub fn InterpolatedForwardCurve::with_interpolator(
  dates : Array[@time.Date],
  forwards : Array[Double],
  day_counter : @time.DayCounter,
  interpolator : @interpolations.InterpolationFactory,
) -> InterpolatedForwardCurve raise @base.QlError {
  InterpolatedForwardCurve::new(dates, forwards, day_counter, interpolator~)
}

///|
/// Calculates the protected zero yield as the time average of forward rates.
pub fn InterpolatedForwardCurveBase::zero_yield_impl(
  self : InterpolatedForwardCurveBase,
  time : Double,
) -> Double raise @base.QlError {
  let interpolation = self.curve.interpolation()
  if time == 0.0 {
    return interpolation.call(time, allow_extrapolation=true)
  }
  let times = self.curve.times()
  @base.ql_require(times.length() > 0, "curve times have not been initialized")
  let last = times.length() - 1
  let max_time = times[last]
  let integral = if time <= max_time {
    interpolation.primitive(time, allow_extrapolation=true)
  } else {
    interpolation.primitive(max_time, allow_extrapolation=true) +
    self.curve.data()[last] * (time - max_time)
  }
  integral / time
}

///|
pub impl @observe.Observable for InterpolatedForwardCurve with fn node(self) {
  self.base_.zero_base_.yield_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for InterpolatedForwardCurve with fn base(
  self,
) {
  self.base_.zero_base_.yield_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for InterpolatedForwardCurve with fn publish_self(
  self,
) {
  publish_yield_term_structure(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedForwardCurve with fn max_date(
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
// 跳跃报价的通知时刻采样按拉取式处理，见 K0046。
pub impl @curvebase.TermStructure for InterpolatedForwardCurve with fn update(
  self,
) {
  YieldTermStructure::update(self)
}

///|
pub impl YieldTermStructure for InterpolatedForwardCurve with fn yield_base(
  self,
) {
  self.base_.zero_base_.yield_base()
}

///|
pub impl YieldTermStructure for InterpolatedForwardCurve with fn zero_yield_impl(
  self,
  time,
) raise @base.QlError {
  self.base_.zero_yield_impl(time)
}

///|
pub impl YieldTermStructure for InterpolatedForwardCurve with fn curve_description(
  self,
) {
  Some(
    YieldCurveDescription::ForwardCurve(
      self.base_.curve.interpolator().kind(),
      self.dates(),
    ),
  )
}

///|
pub impl ZeroYieldStructure for InterpolatedForwardCurve with fn zero_base(self) {
  self.base_.zero_base_
}

///|
pub fn InterpolatedForwardCurve::times(
  self : InterpolatedForwardCurve,
) -> Array[Double] {
  self.base_.curve.times().copy()
}

///|
pub fn InterpolatedForwardCurve::dates(
  self : InterpolatedForwardCurve,
) -> Array[@time.Date] {
  self.base_.dates()
}

///|
pub fn InterpolatedForwardCurve::data(
  self : InterpolatedForwardCurve,
) -> Array[Double] {
  self.base_.curve.data().copy()
}

///|
pub fn InterpolatedForwardCurve::forwards(
  self : InterpolatedForwardCurve,
) -> Array[Double] {
  self.data()
}

///|
pub fn InterpolatedForwardCurve::nodes(
  self : InterpolatedForwardCurve,
) -> Array[(@time.Date, Double)] {
  let dates = self.base_.dates_
  let data = self.base_.curve.data()
  Array::makei(dates.length(), index => (dates[index], data[index]))
}
