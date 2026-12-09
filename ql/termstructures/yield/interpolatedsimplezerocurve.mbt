// Ported from QuantLib v1.44 ql/termstructures/yield/interpolatedsimplezerocurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004, 2005, 2006, 2007, 2008 StatPro Italia srl
// Copyright (C) 2009 Ferdinando Ametrano
// Copyright (C) 2019 SoftSolutions! S.r.l.

///|
/// State shared by the public simple zero curve and its protected C++ base.
pub struct InterpolatedSimpleZeroCurveBase {
  priv yield_base_ : YieldTermStructureBase
  priv curve : @termstructures.InterpolatedCurveBase
  priv mut dates_ : Array[@time.Date]
}

///|
/// Interpolated simply compounded zero rates. Collection inspectors return
/// copies, following K0033.
pub struct InterpolatedSimpleZeroCurve {
  priv base_ : InterpolatedSimpleZeroCurveBase
}

///|
fn InterpolatedSimpleZeroCurveBase::empty(
  yield_base_ : YieldTermStructureBase,
  interpolator : @interpolations.InterpolationFactory?,
) -> InterpolatedSimpleZeroCurveBase {
  {
    yield_base_,
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(linear_zero_factory()),
    ),
    dates_: [],
  }
}

///|
/// Protected constructor with an unset reference date in C++.
pub fn InterpolatedSimpleZeroCurveBase::new(
  day_counter? : @time.DayCounter,
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedSimpleZeroCurveBase {
  InterpolatedSimpleZeroCurveBase::empty(
    YieldTermStructureBase::new(day_counter?),
    interpolator,
  )
}

///|
/// Protected constructor with a fixed reference date in C++.
pub fn InterpolatedSimpleZeroCurveBase::with_reference_date(
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedSimpleZeroCurveBase raise @base.QlError {
  let yield_base = YieldTermStructureBase::with_reference_date(
    reference_date,
    day_counter~,
    jumps?,
    jump_dates?,
  )
  InterpolatedSimpleZeroCurveBase::empty(yield_base, interpolator)
}

///|
/// Protected constructor with a moving reference date in C++.
pub fn InterpolatedSimpleZeroCurveBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedSimpleZeroCurveBase raise @base.QlError {
  let yield_base = YieldTermStructureBase::with_settlement_days(
    settlement_days,
    calendar,
    day_counter~,
    jumps?,
    jump_dates?,
  )
  InterpolatedSimpleZeroCurveBase::empty(yield_base, interpolator)
}

///|
pub fn InterpolatedSimpleZeroCurveBase::yield_base(
  self : InterpolatedSimpleZeroCurveBase,
) -> YieldTermStructureBase {
  self.yield_base_
}

///|
/// Returns the C++ protected interpolation state.
pub fn InterpolatedSimpleZeroCurveBase::curve_base(
  self : InterpolatedSimpleZeroCurveBase,
) -> @termstructures.InterpolatedCurveBase {
  self.curve
}

///|
/// Returns a copy of the C++ protected date sequence.
pub fn InterpolatedSimpleZeroCurveBase::dates(
  self : InterpolatedSimpleZeroCurveBase,
) -> Array[@time.Date] {
  self.dates_.copy()
}

///|
/// Replaces the C++ protected date sequence.
pub fn InterpolatedSimpleZeroCurveBase::set_dates(
  self : InterpolatedSimpleZeroCurveBase,
  dates : Array[@time.Date],
) -> Unit {
  self.dates_ = dates.copy()
}

///|
pub fn InterpolatedSimpleZeroCurve::new(
  dates : Array[@time.Date],
  zero_rates : Array[Double],
  day_counter : @time.DayCounter,
  calendar? : @time.Calendar,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedSimpleZeroCurve raise @base.QlError {
  @base.ql_require(dates.length() > 0, "not enough input dates given")
  @base.ql_require(
    dates.length() == zero_rates.length(),
    "dates/data count mismatch",
  )
  let factory = match interpolator {
    Some(factory) => factory
    None => {
      @base.ql_require(
        dates.length() >= @interpolations.LINEAR_REQUIRED_POINTS,
        "not enough input dates given",
      )
      linear_zero_factory()
    }
  }
  let yield_base = YieldTermStructureBase::with_reference_date(
    dates[0],
    calendar?,
    day_counter~,
    jumps?,
    jump_dates?,
  )
  let curve = @termstructures.InterpolatedCurveBase::new(
    [],
    zero_rates,
    factory,
  )
  let base = InterpolatedSimpleZeroCurveBase::{
    yield_base_: yield_base,
    curve,
    dates_: dates.copy(),
  }
  curve.setup_times(base.dates_, dates[0], day_counter)
  curve.setup_interpolation()
  curve.interpolation().update()
  { base_: base, }
}

///|
pub fn InterpolatedSimpleZeroCurve::with_calendar_interpolator(
  dates : Array[@time.Date],
  zero_rates : Array[Double],
  day_counter : @time.DayCounter,
  calendar : @time.Calendar,
  interpolator : @interpolations.InterpolationFactory,
) -> InterpolatedSimpleZeroCurve raise @base.QlError {
  InterpolatedSimpleZeroCurve::new(
    dates,
    zero_rates,
    day_counter,
    calendar~,
    interpolator~,
  )
}

///|
pub fn InterpolatedSimpleZeroCurve::with_interpolator(
  dates : Array[@time.Date],
  zero_rates : Array[Double],
  day_counter : @time.DayCounter,
  interpolator : @interpolations.InterpolationFactory,
) -> InterpolatedSimpleZeroCurve raise @base.QlError {
  InterpolatedSimpleZeroCurve::new(
    dates,
    zero_rates,
    day_counter,
    interpolator~,
  )
}

///|
pub fn InterpolatedSimpleZeroCurveBase::discount_impl(
  self : InterpolatedSimpleZeroCurveBase,
  time : Double,
) -> Double raise @base.QlError {
  let times = self.curve.times()
  @base.ql_require(times.length() > 0, "curve times have not been initialized")
  let last = times.length() - 1
  let rate = if time <= times[last] {
    self.curve.interpolation().call(time, allow_extrapolation=true)
  } else {
    let max_time = times[last]
    let max_zero = self.curve.data()[last]
    let max_forward = max_zero +
      max_time * self.curve.interpolation().derivative(max_time)
    (max_zero * max_time + max_forward * (time - max_time)) / time
  }
  1.0 / (1.0 + rate * time)
}

///|
pub impl @observe.Observable for InterpolatedSimpleZeroCurve with fn node(self) {
  self.base_.yield_base_.term_structure().node
}

///|
pub impl @curvebase.TermStructure for InterpolatedSimpleZeroCurve with fn base(
  self,
) {
  self.base_.yield_base_.term_structure()
}

///|
pub impl @curvebase.TermStructure for InterpolatedSimpleZeroCurve with fn publish_self(
  self,
) {
  publish_yield_term_structure(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedSimpleZeroCurve with fn max_date(
  self,
) {
  self.base_.dates_[self.base_.dates_.length() - 1]
}

///|
// 跳跃报价的通知时刻采样按拉取式处理，见 K0046。
pub impl @curvebase.TermStructure for InterpolatedSimpleZeroCurve with fn update(
  self,
) {
  YieldTermStructure::update(self)
}

///|
pub impl YieldTermStructure for InterpolatedSimpleZeroCurve with fn yield_base(
  self,
) {
  self.base_.yield_base_
}

///|
pub impl YieldTermStructure for InterpolatedSimpleZeroCurve with fn discount_impl(
  self,
  time,
) raise @base.QlError {
  self.base_.discount_impl(time)
}

///|
pub fn InterpolatedSimpleZeroCurve::times(
  self : InterpolatedSimpleZeroCurve,
) -> Array[Double] {
  self.base_.curve.times().copy()
}

///|
pub fn InterpolatedSimpleZeroCurve::dates(
  self : InterpolatedSimpleZeroCurve,
) -> Array[@time.Date] {
  self.base_.dates_.copy()
}

///|
pub fn InterpolatedSimpleZeroCurve::data(
  self : InterpolatedSimpleZeroCurve,
) -> Array[Double] {
  self.base_.curve.data().copy()
}

///|
pub fn InterpolatedSimpleZeroCurve::zero_rates(
  self : InterpolatedSimpleZeroCurve,
) -> Array[Double] {
  self.data()
}

///|
pub fn InterpolatedSimpleZeroCurve::nodes(
  self : InterpolatedSimpleZeroCurve,
) -> Array[(@time.Date, Double)] {
  let dates = self.base_.dates_
  let rates = self.base_.curve.data()
  Array::makei(dates.length(), index => (dates[index], rates[index]))
}
