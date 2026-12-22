// Ported from QuantLib v1.44 ql/termstructures/credit/interpolatedhazardratecurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Jose Aparicio
// Copyright (C) 2008 Chris Kenyon
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2008, 2009 StatPro Italia srl

///|
pub struct InterpolatedHazardRateCurveBase {
  priv hazard_base_ : HazardRateStructureBase
  priv curve : @termstructures.InterpolatedCurveBase
  priv mut dates_ : Array[@time.Date]
}

///|
pub struct InterpolatedHazardRateCurve {
  priv base_ : InterpolatedHazardRateCurveBase
}

///|
fn hazard_rate_curve_factory() -> @interpolations.InterpolationFactory {
  @interpolations.InterpolationFactory::with_update_flag(
    (times, rates, update) => {
      @interpolations.Linear::interpolate(times, rates, update~)
    },
    kind=@interpolations.InterpolationKind::LinearKind,
  )
}

///|
pub fn InterpolatedHazardRateCurveBase::new(
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedHazardRateCurveBase raise @base.QlError {
  {
    hazard_base_: HazardRateStructureBase::new(
      day_counter?,
      jumps?,
      jump_dates?,
    ),
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(hazard_rate_curve_factory()),
    ),
    dates_: [],
  }
}

///|
pub fn InterpolatedHazardRateCurveBase::with_reference_date(
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedHazardRateCurveBase raise @base.QlError {
  {
    hazard_base_: HazardRateStructureBase::with_reference_date(
      reference_date,
      day_counter~,
      jumps?,
      jump_dates?,
    ),
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(hazard_rate_curve_factory()),
    ),
    dates_: [],
  }
}

///|
pub fn InterpolatedHazardRateCurveBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedHazardRateCurveBase raise @base.QlError {
  {
    hazard_base_: HazardRateStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      day_counter~,
      jumps?,
      jump_dates?,
    ),
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(hazard_rate_curve_factory()),
    ),
    dates_: [],
  }
}

///|
pub fn InterpolatedHazardRateCurveBase::hazard_base(
  self : InterpolatedHazardRateCurveBase,
) -> HazardRateStructureBase {
  self.hazard_base_
}

///|
pub fn InterpolatedHazardRateCurveBase::curve_base(
  self : InterpolatedHazardRateCurveBase,
) -> @termstructures.InterpolatedCurveBase {
  self.curve
}

///|
pub fn InterpolatedHazardRateCurveBase::dates(
  self : InterpolatedHazardRateCurveBase,
) -> Array[@time.Date] {
  self.dates_.copy()
}

///|
pub fn InterpolatedHazardRateCurveBase::set_dates(
  self : InterpolatedHazardRateCurveBase,
  dates : Array[@time.Date],
) -> Unit {
  self.dates_ = dates.copy()
}

///|
pub fn InterpolatedHazardRateCurve::new(
  dates : Array[@time.Date],
  hazard_rates : Array[Double],
  day_counter : @time.DayCounter,
  calendar? : @time.Calendar,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedHazardRateCurve raise @base.QlError {
  @base.ql_require(dates.length() > 0, "not enough input dates given")
  @base.ql_require(
    hazard_rates.length() == dates.length(),
    "dates/data count mismatch",
  )
  for rate in hazard_rates {
    @base.ql_require(rate >= 0.0, "negative hazard rate")
  }
  let hazard_base = HazardRateStructureBase::with_reference_date(
    dates[0],
    calendar?,
    day_counter~,
    jumps?,
    jump_dates?,
  )
  let curve = @termstructures.InterpolatedCurveBase::new(
    [],
    hazard_rates.copy(),
    interpolator.unwrap_or(hazard_rate_curve_factory()),
  )
  curve.setup_times(dates, dates[0], day_counter)
  curve.setup_interpolation()
  { base_: { hazard_base_: hazard_base, curve, dates_: dates.copy(), }, }
}

///|
pub impl @observe.Observable for InterpolatedHazardRateCurve with fn node(self) {
  self.base_.hazard_base_.default_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for InterpolatedHazardRateCurve with fn publish_self(
  self,
) {
  publish_default_probability_term_structure(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedHazardRateCurve with fn base(
  self,
) {
  self.base_.hazard_base_.default_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for InterpolatedHazardRateCurve with fn max_date(
  self,
) {
  self.base_.dates_[self.base_.dates_.length() - 1]
}

///|
pub impl HazardRateStructure for InterpolatedHazardRateCurve with fn hazard_rate_base(
  self,
) {
  self.base_.hazard_base_
}

///|
pub impl DefaultProbabilityTermStructure for InterpolatedHazardRateCurve with fn default_base(
  self,
) {
  self.base_.hazard_base_.default_base()
}

///|
pub impl DefaultProbabilityTermStructure for InterpolatedHazardRateCurve with fn curve_description(
  self,
) {
  Some(
    DefaultCurveDescription::HazardRateCurve(
      self.base_.curve_base().interpolator().kind(),
      self.dates(),
    ),
  )
}

///|
pub impl DefaultProbabilityTermStructure for InterpolatedHazardRateCurve with fn hazard_rate_impl(
  self,
  time,
) raise @base.QlError {
  let times = self.base_.curve.times()
  let last = times.length() - 1
  if time == times[last] {
    self.base_.curve.data()[last]
  } else if time < times[last] {
    self.base_.curve.interpolation().call(time, allow_extrapolation=true)
  } else {
    self.base_.curve.data()[last]
  }
}

///|
pub impl DefaultProbabilityTermStructure for InterpolatedHazardRateCurve with fn default_density_impl(
  self,
  time,
) raise @base.QlError {
  HazardRateStructure::hazard_default_density(self, time)
}

///|
pub impl DefaultProbabilityTermStructure for InterpolatedHazardRateCurve with fn survival_probability_impl(
  self,
  time,
) raise @base.QlError {
  if time == 0.0 {
    return 1.0
  }
  let times = self.base_.curve.times()
  let data = self.base_.curve.data()
  let last = times.length() - 1
  let interpolation = self.base_.curve.interpolation()
  let integral = if time <= times[last] {
    interpolation.primitive(time, allow_extrapolation=true)
  } else {
    interpolation.primitive(times[last], allow_extrapolation=true) +
    data[last] * (time - times[last])
  }
  @core_math.exp(-integral)
}

///|
pub fn InterpolatedHazardRateCurve::times(
  self : InterpolatedHazardRateCurve,
) -> Array[Double] {
  self.base_.curve.times().copy()
}

///|
pub fn InterpolatedHazardRateCurve::dates(
  self : InterpolatedHazardRateCurve,
) -> Array[@time.Date] {
  self.base_.dates()
}

///|
pub fn InterpolatedHazardRateCurve::data(
  self : InterpolatedHazardRateCurve,
) -> Array[Double] {
  self.base_.curve.data().copy()
}

///|
pub fn InterpolatedHazardRateCurve::hazard_rates(
  self : InterpolatedHazardRateCurve,
) -> Array[Double] {
  self.data()
}

///|
pub fn InterpolatedHazardRateCurve::nodes(
  self : InterpolatedHazardRateCurve,
) -> Array[(@time.Date, Double)] {
  let dates = self.base_.dates_
  let data = self.base_.curve.data()
  Array::makei(dates.length(), i => (dates[i], data[i]))
}
