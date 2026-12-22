// Ported from QuantLib v1.44 ql/termstructures/yield/discountcurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Decillion Pty(Ltd)
// Copyright (C) 2005, 2006, 2008, 2009 StatPro Italia srl
// Copyright (C) 2009, 2015 Ferdinando Ametrano
// Copyright (C) 2015 Paolo Mazzocchi

///|
/// Interpolated discount-factor curve state. The C++ members corresponding
/// to this state are protected and can be used by derived curve types.
pub struct InterpolatedDiscountCurveBase {
  priv yield_base : YieldTermStructureBase
  priv curve : @termstructures.InterpolatedCurveBase
  priv mut dates_ : Array[@time.Date]
}

///|
/// Log-linear discount curve. Container inspectors return copies, following
/// the approved const-reference mapping in K0033.
pub struct InterpolatedDiscountCurve {
  priv base_ : InterpolatedDiscountCurveBase
}

///|
pub type DiscountCurve = InterpolatedDiscountCurve

///|
fn log_linear_factory() -> @interpolations.InterpolationFactory {
  @interpolations.InterpolationFactory::without_update_flag(
    fn(times : Array[Double], discounts : Array[Double]) raise @base.QlError {
      @interpolations.LogLinear::interpolate(times, discounts)
    },
    kind=@interpolations.InterpolationKind::LogLinearKind,
  )
}

///|
/// Creates protected interpolated-curve state with an unset reference date.
pub fn InterpolatedDiscountCurveBase::new(
  day_counter? : @time.DayCounter,
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedDiscountCurveBase {
  {
    yield_base: YieldTermStructureBase::new(day_counter?),
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(log_linear_factory()),
    ),
    dates_: [],
  }
}

///|
/// Creates protected interpolated-curve state with a fixed reference date.
pub fn InterpolatedDiscountCurveBase::with_reference_date(
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedDiscountCurveBase raise @base.QlError {
  {
    yield_base: YieldTermStructureBase::with_reference_date(
      reference_date,
      day_counter~,
      jumps?,
      jump_dates?,
    ),
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(log_linear_factory()),
    ),
    dates_: [],
  }
}

///|
/// Creates protected interpolated-curve state with a moving reference date.
pub fn InterpolatedDiscountCurveBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedDiscountCurveBase raise @base.QlError {
  {
    yield_base: YieldTermStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      day_counter~,
      jumps?,
      jump_dates?,
    ),
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(log_linear_factory()),
    ),
    dates_: [],
  }
}

///|
/// Returns the protected interpolated-curve state.
pub fn InterpolatedDiscountCurveBase::curve_base(
  self : InterpolatedDiscountCurveBase,
) -> @termstructures.InterpolatedCurveBase {
  self.curve
}

///|
/// Returns the protected yield-structure state.
pub fn InterpolatedDiscountCurveBase::yield_base(
  self : InterpolatedDiscountCurveBase,
) -> YieldTermStructureBase {
  self.yield_base
}

///|
/// Returns a copy of the protected dates.
pub fn InterpolatedDiscountCurveBase::dates(
  self : InterpolatedDiscountCurveBase,
) -> Array[@time.Date] {
  self.dates_.copy()
}

///|
/// Replaces the protected date sequence.
pub fn InterpolatedDiscountCurveBase::set_dates(
  self : InterpolatedDiscountCurveBase,
  dates : Array[@time.Date],
) -> Unit {
  self.dates_ = dates.copy()
}

///|
pub fn InterpolatedDiscountCurve::new(
  dates : Array[@time.Date],
  discounts : Array[Double],
  day_counter : @time.DayCounter,
  calendar? : @time.Calendar,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedDiscountCurve raise @base.QlError {
  @base.ql_require(dates.length() > 0, "empty dates")
  let yield_base = YieldTermStructureBase::with_reference_date(
    dates[0],
    calendar?,
    day_counter~,
    jumps?,
    jump_dates?,
  )
  let interpolator = interpolator.unwrap_or(log_linear_factory())
  let curve = @termstructures.InterpolatedCurveBase::new(
    [],
    discounts,
    interpolator,
  )
  let base = { yield_base, curve, dates_: dates.copy(), }
  base.initialize()
  { base_: base, }
}

///|
pub fn InterpolatedDiscountCurve::with_calendar_interpolator(
  dates : Array[@time.Date],
  discounts : Array[Double],
  day_counter : @time.DayCounter,
  calendar : @time.Calendar,
  interpolator : @interpolations.InterpolationFactory,
) -> InterpolatedDiscountCurve raise @base.QlError {
  InterpolatedDiscountCurve::new(
    dates,
    discounts,
    day_counter,
    calendar~,
    interpolator~,
  )
}

///|
pub fn InterpolatedDiscountCurve::with_interpolator(
  dates : Array[@time.Date],
  discounts : Array[Double],
  day_counter : @time.DayCounter,
  interpolator : @interpolations.InterpolationFactory,
) -> InterpolatedDiscountCurve raise @base.QlError {
  InterpolatedDiscountCurve::new(dates, discounts, day_counter, interpolator~)
}

///|
pub fn InterpolatedDiscountCurveBase::initialize(
  self : InterpolatedDiscountCurveBase,
) -> Unit raise @base.QlError {
  @base.ql_require(self.dates_.length() > 0, "not enough input dates given")
  let data = self.curve.data()
  @base.ql_require(
    data.length() == self.dates_.length(),
    "dates/data count mismatch",
  )
  @base.ql_require(
    data[0] == 1.0,
    "the first discount must be == 1.0 to flag the corresponding date as reference date",
  )
  for i in 1..<data.length() {
    @base.ql_require(data[i] > 0.0, "negative discount")
  }
  self.curve.setup_times(
    self.dates_,
    self.dates_[0],
    self.yield_base.term_structure().day_counter(),
  )
  self.curve.setup_interpolation()
}

///|
/// Calculates a discount factor with flat-forward extrapolation. This is the
/// protected YieldTermStructure implementation in the C++ class.
pub fn InterpolatedDiscountCurveBase::discount_impl(
  self : InterpolatedDiscountCurveBase,
  time : Double,
) -> Double raise @base.QlError {
  let times = self.curve.times()
  let data = self.curve.data()
  let last = times.length() - 1
  if time <= times[last] {
    self.curve.interpolation().call(time, allow_extrapolation=true)
  } else {
    let max_time = times[last]
    let max_discount = data[last]
    let instantaneous_forward = -self.curve
      .interpolation()
      .derivative(max_time, allow_extrapolation=true) /
      max_discount
    max_discount * @math.exp(-instantaneous_forward * (time - max_time))
  }
}

///|
pub impl @observe.Observable for InterpolatedDiscountCurve with fn node(self) {
  self.base_.yield_base.term_structure().node
}

///|
pub impl @curvebase.TermStructure for InterpolatedDiscountCurve with fn base(
  self,
) {
  self.base_.yield_base.term_structure()
}

///|
pub impl @curvebase.TermStructure for InterpolatedDiscountCurve with fn publish_self(
  self,
) {
  publish_yield_term_structure(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedDiscountCurve with fn max_date(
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
pub impl @curvebase.TermStructure for InterpolatedDiscountCurve with fn update(
  self,
) {
  YieldTermStructure::update(self)
}

///|
pub impl YieldTermStructure for InterpolatedDiscountCurve with fn yield_base(
  self,
) {
  self.base_.yield_base
}

///|
pub impl YieldTermStructure for InterpolatedDiscountCurve with fn discount_impl(
  self,
  time,
) raise @base.QlError {
  self.base_.discount_impl(time)
}

///|
pub impl YieldTermStructure for InterpolatedDiscountCurve with fn curve_description(
  self,
) {
  Some(
    YieldCurveDescription::DiscountCurve(
      self.base_.curve_base().interpolator().kind(),
      self.dates(),
    ),
  )
}

///|
pub fn InterpolatedDiscountCurve::times(
  self : InterpolatedDiscountCurve,
) -> Array[Double] {
  self.base_.curve.times().copy()
}

///|
pub fn InterpolatedDiscountCurve::dates(
  self : InterpolatedDiscountCurve,
) -> Array[@time.Date] {
  self.base_.dates_.copy()
}

///|
pub fn InterpolatedDiscountCurve::data(
  self : InterpolatedDiscountCurve,
) -> Array[Double] {
  self.base_.curve.data().copy()
}

///|
pub fn InterpolatedDiscountCurve::discounts(
  self : InterpolatedDiscountCurve,
) -> Array[Double] {
  self.base_.curve.data().copy()
}

///|
pub fn InterpolatedDiscountCurve::nodes(
  self : InterpolatedDiscountCurve,
) -> Array[(@time.Date, Double)] {
  let dates = self.base_.dates_
  let data = self.base_.curve.data()
  let result = Array::make(dates.length(), (dates[0], 0.0))
  for index in 0..<dates.length() {
    result[index] = (dates[index], data[index])
  }
  result
}
