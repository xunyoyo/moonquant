// Ported from QuantLib v1.44 ql/termstructures/yield/zerocurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004, 2005, 2006, 2007, 2008 StatPro Italia srl
// Copyright (C) 2009, 2015 Ferdinando Ametrano
// Copyright (C) 2015 Paolo Mazzocchi

///|
/// State for derived zero curves, including the C++ protected members.
pub struct InterpolatedZeroCurveBase {
  priv zero_base_ : ZeroYieldStructureBase
  priv curve : @termstructures.InterpolatedCurveBase
  priv mut dates_ : Array[@time.Date]
}

///|
/// Defaults to linear interpolation. Inspectors return copies (K0033).
pub struct InterpolatedZeroCurve {
  priv base_ : InterpolatedZeroCurveBase
}

///|
pub type ZeroCurve = InterpolatedZeroCurve

///|
fn linear_zero_factory() -> @interpolations.InterpolationFactory {
  @interpolations.InterpolationFactory::with_update_flag(
    (times, yields, update) => {
      @interpolations.Linear::interpolate(times, yields, update~)
    },
    kind=@interpolations.InterpolationKind::LinearKind,
  )
}

///|
fn InterpolatedZeroCurveBase::empty(
  zero_base_ : ZeroYieldStructureBase,
  interpolator : @interpolations.InterpolationFactory?,
) -> InterpolatedZeroCurveBase {
  {
    zero_base_,
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(linear_zero_factory()),
    ),
    dates_: [],
  }
}

///|
/// Protected constructor with an unset reference date in C++.
pub fn InterpolatedZeroCurveBase::new(
  day_counter? : @time.DayCounter,
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedZeroCurveBase {
  InterpolatedZeroCurveBase::empty(
    ZeroYieldStructureBase::new(day_counter?),
    interpolator,
  )
}

///|
/// Protected constructor with a fixed reference date in C++.
pub fn InterpolatedZeroCurveBase::with_reference_date(
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedZeroCurveBase raise @base.QlError {
  let zero_base = ZeroYieldStructureBase::with_reference_date(
    reference_date,
    day_counter~,
    jumps?,
    jump_dates?,
  )
  InterpolatedZeroCurveBase::empty(zero_base, interpolator)
}

///|
/// Protected constructor with a moving reference date in C++.
pub fn InterpolatedZeroCurveBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedZeroCurveBase raise @base.QlError {
  let zero_base = ZeroYieldStructureBase::with_settlement_days(
    settlement_days,
    calendar,
    day_counter~,
    jumps?,
    jump_dates?,
  )
  InterpolatedZeroCurveBase::empty(zero_base, interpolator)
}

///|
pub fn InterpolatedZeroCurveBase::zero_base(
  self : InterpolatedZeroCurveBase,
) -> ZeroYieldStructureBase {
  self.zero_base_
}

///|
/// Returns the C++ protected interpolation state.
pub fn InterpolatedZeroCurveBase::curve_base(
  self : InterpolatedZeroCurveBase,
) -> @termstructures.InterpolatedCurveBase {
  self.curve
}

///|
/// Returns a copy of the C++ protected date sequence.
pub fn InterpolatedZeroCurveBase::dates(
  self : InterpolatedZeroCurveBase,
) -> Array[@time.Date] {
  self.dates_.copy()
}

///|
/// Replaces the C++ protected date sequence.
pub fn InterpolatedZeroCurveBase::set_dates(
  self : InterpolatedZeroCurveBase,
  dates : Array[@time.Date],
) -> Unit {
  self.dates_ = dates.copy()
}

///|
/// Sets up a zero curve and converts its input rates to continuous compounding.
/// An explicit interpolation factory validates its own minimum sample count.
pub fn InterpolatedZeroCurve::new(
  dates : Array[@time.Date],
  yields : Array[Double],
  day_counter : @time.DayCounter,
  calendar? : @time.Calendar,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
  compounding~ : @curvebase.Compounding = Continuous,
  frequency~ : @time.Frequency = Annual,
) -> InterpolatedZeroCurve raise @base.QlError {
  @base.ql_require(dates.length() > 0, "not enough input dates given")
  let zero_base = ZeroYieldStructureBase::with_reference_date(
    dates[0],
    calendar?,
    day_counter~,
    jumps?,
    jump_dates?,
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
  @base.ql_require(
    yields.length() == dates.length(),
    "dates/data count mismatch",
  )
  let curve = @termstructures.InterpolatedCurveBase::new([], yields, factory)
  let base = InterpolatedZeroCurveBase::{
    zero_base_: zero_base,
    curve,
    dates_: dates.copy(),
  }
  curve.setup_times(base.dates_, dates[0], day_counter)
  if compounding != Continuous {
    let times = curve.times()
    let data = curve.data()
    for index in 0..<data.length() {
      // The reference date has time zero. QuantLib uses one day there.
      let time = if index == 0 { 1.0 / 365.0 } else { times[index] }
      let rate = @curvebase.InterestRate::from_rate(
        data[index],
        day_counter,
        compounding,
        frequency,
      )
      data[index] = rate.equivalent_rate(Continuous, NoFrequency, time).rate()
    }
  }
  curve.setup_interpolation()
  curve.interpolation().update()
  { base_: base, }
}

///|
pub fn InterpolatedZeroCurve::with_calendar_interpolator(
  dates : Array[@time.Date],
  yields : Array[Double],
  day_counter : @time.DayCounter,
  calendar : @time.Calendar,
  interpolator : @interpolations.InterpolationFactory,
  compounding~ : @curvebase.Compounding = Continuous,
  frequency~ : @time.Frequency = Annual,
) -> InterpolatedZeroCurve raise @base.QlError {
  InterpolatedZeroCurve::new(
    dates,
    yields,
    day_counter,
    calendar~,
    interpolator~,
    compounding~,
    frequency~,
  )
}

///|
pub fn InterpolatedZeroCurve::with_interpolator(
  dates : Array[@time.Date],
  yields : Array[Double],
  day_counter : @time.DayCounter,
  interpolator : @interpolations.InterpolationFactory,
  compounding~ : @curvebase.Compounding = Continuous,
  frequency~ : @time.Frequency = Annual,
) -> InterpolatedZeroCurve raise @base.QlError {
  InterpolatedZeroCurve::new(
    dates,
    yields,
    day_counter,
    interpolator~,
    compounding~,
    frequency~,
  )
}

///|
/// Calculates the protected zero yield with flat-forward extrapolation.
pub fn InterpolatedZeroCurveBase::zero_yield_impl(
  self : InterpolatedZeroCurveBase,
  time : Double,
) -> Double raise @base.QlError {
  let times = self.curve.times()
  @base.ql_require(times.length() > 0, "curve times have not been initialized")
  let last = times.length() - 1
  let max_time = times[last]
  let interpolation = self.curve.interpolation()
  if time <= max_time {
    interpolation.call(time, allow_extrapolation=true)
  } else {
    let max_zero = self.curve.data()[last]
    let max_forward = max_zero + max_time * interpolation.derivative(max_time)
    (max_zero * max_time + max_forward * (time - max_time)) / time
  }
}

///|
pub impl @observe.Observable for InterpolatedZeroCurve with fn node(self) {
  self.base_.zero_base_.yield_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for InterpolatedZeroCurve with fn base(self) {
  self.base_.zero_base_.yield_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for InterpolatedZeroCurve with fn publish_self(
  self,
) {
  publish_yield_term_structure(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedZeroCurve with fn max_date(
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
pub impl @curvebase.TermStructure for InterpolatedZeroCurve with fn update(self) {
  YieldTermStructure::update(self)
}

///|
pub impl YieldTermStructure for InterpolatedZeroCurve with fn yield_base(self) {
  self.base_.zero_base_.yield_base()
}

///|
pub impl YieldTermStructure for InterpolatedZeroCurve with fn zero_yield_impl(
  self,
  time,
) raise @base.QlError {
  self.base_.zero_yield_impl(time)
}

///|
pub impl ZeroYieldStructure for InterpolatedZeroCurve with fn zero_base(self) {
  self.base_.zero_base_
}

///|
pub fn InterpolatedZeroCurve::times(
  self : InterpolatedZeroCurve,
) -> Array[Double] {
  self.base_.curve.times().copy()
}

///|
pub fn InterpolatedZeroCurve::dates(
  self : InterpolatedZeroCurve,
) -> Array[@time.Date] {
  self.base_.dates()
}

///|
pub fn InterpolatedZeroCurve::data(
  self : InterpolatedZeroCurve,
) -> Array[Double] {
  self.base_.curve.data().copy()
}

///|
pub fn InterpolatedZeroCurve::zero_rates(
  self : InterpolatedZeroCurve,
) -> Array[Double] {
  self.data()
}

///|
pub fn InterpolatedZeroCurve::nodes(
  self : InterpolatedZeroCurve,
) -> Array[(@time.Date, Double)] {
  let dates = self.base_.dates_
  let data = self.base_.curve.data()
  Array::makei(dates.length(), index => (dates[index], data[index]))
}
