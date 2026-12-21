// Ported from QuantLib v1.44 ql/termstructures/credit/interpolateddefaultdensitycurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Chris Kenyon
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2008, 2009 StatPro Italia srl

///|
pub struct InterpolatedDefaultDensityCurveBase {
  priv density_base_ : DefaultDensityStructureBase
  priv curve : @termstructures.InterpolatedCurveBase
  priv mut dates_ : Array[@time.Date]
}

///|
pub struct InterpolatedDefaultDensityCurve {
  priv base_ : InterpolatedDefaultDensityCurveBase
}

///|
fn default_density_curve_factory() -> @interpolations.InterpolationFactory {
  @interpolations.InterpolationFactory::with_update_flag(
    (times, densities, update) => {
      @interpolations.Linear::interpolate(times, densities, update~)
    },
    kind=@interpolations.InterpolationKind::LinearKind,
  )
}

///|
pub fn InterpolatedDefaultDensityCurveBase::new(
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedDefaultDensityCurveBase raise @base.QlError {
  {
    density_base_: DefaultDensityStructureBase::new(
      day_counter?,
      jumps?,
      jump_dates?,
    ),
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(default_density_curve_factory()),
    ),
    dates_: [],
  }
}

///|
pub fn InterpolatedDefaultDensityCurveBase::with_reference_date(
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedDefaultDensityCurveBase raise @base.QlError {
  {
    density_base_: DefaultDensityStructureBase::with_reference_date(
      reference_date,
      day_counter~,
      jumps?,
      jump_dates?,
    ),
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(default_density_curve_factory()),
    ),
    dates_: [],
  }
}

///|
pub fn InterpolatedDefaultDensityCurveBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedDefaultDensityCurveBase raise @base.QlError {
  {
    density_base_: DefaultDensityStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      day_counter~,
      jumps?,
      jump_dates?,
    ),
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(default_density_curve_factory()),
    ),
    dates_: [],
  }
}

///|
pub fn InterpolatedDefaultDensityCurveBase::density_base(
  self : InterpolatedDefaultDensityCurveBase,
) -> DefaultDensityStructureBase {
  self.density_base_
}

///|
pub fn InterpolatedDefaultDensityCurveBase::curve_base(
  self : InterpolatedDefaultDensityCurveBase,
) -> @termstructures.InterpolatedCurveBase {
  self.curve
}

///|
pub fn InterpolatedDefaultDensityCurveBase::dates(
  self : InterpolatedDefaultDensityCurveBase,
) -> Array[@time.Date] {
  self.dates_.copy()
}

///|
pub fn InterpolatedDefaultDensityCurveBase::set_dates(
  self : InterpolatedDefaultDensityCurveBase,
  dates : Array[@time.Date],
) -> Unit {
  self.dates_ = dates.copy()
}

///|
pub fn InterpolatedDefaultDensityCurve::new(
  dates : Array[@time.Date],
  densities : Array[Double],
  day_counter : @time.DayCounter,
  calendar? : @time.Calendar,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedDefaultDensityCurve raise @base.QlError {
  @base.ql_require(dates.length() > 0, "not enough input dates given")
  @base.ql_require(
    densities.length() == dates.length(),
    "dates/data count mismatch",
  )
  for density in densities {
    @base.ql_require(density >= 0.0, "negative default density")
  }
  let density_base = DefaultDensityStructureBase::with_reference_date(
    dates[0],
    calendar?,
    day_counter~,
    jumps?,
    jump_dates?,
  )
  let curve = @termstructures.InterpolatedCurveBase::new(
    [],
    densities.copy(),
    interpolator.unwrap_or(default_density_curve_factory()),
  )
  curve.setup_times(dates, dates[0], day_counter)
  curve.setup_interpolation()
  { base_: { density_base_: density_base, curve, dates_: dates.copy(), }, }
}

///|
pub impl @observe.Observable for InterpolatedDefaultDensityCurve with fn node(
  self,
) {
  self.base_.density_base_.default_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for InterpolatedDefaultDensityCurve with fn publish_self(
  self,
) {
  publish_default_probability_term_structure(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedDefaultDensityCurve with fn base(
  self,
) {
  self.base_.density_base_.default_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for InterpolatedDefaultDensityCurve with fn max_date(
  self,
) {
  self.base_.dates_[self.base_.dates_.length() - 1]
}

///|
pub impl DefaultDensityStructure for InterpolatedDefaultDensityCurve with fn default_density_base(
  self,
) {
  self.base_.density_base_
}

///|
pub impl DefaultProbabilityTermStructure for InterpolatedDefaultDensityCurve with fn default_base(
  self,
) {
  self.base_.density_base_.default_base()
}

///|
pub impl DefaultProbabilityTermStructure for InterpolatedDefaultDensityCurve with fn default_density_impl(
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
pub impl DefaultProbabilityTermStructure for InterpolatedDefaultDensityCurve with fn survival_probability_impl(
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
  (1.0 - integral).max(0.0)
}

///|
pub fn InterpolatedDefaultDensityCurve::times(
  self : InterpolatedDefaultDensityCurve,
) -> Array[Double] {
  self.base_.curve.times().copy()
}

///|
pub fn InterpolatedDefaultDensityCurve::dates(
  self : InterpolatedDefaultDensityCurve,
) -> Array[@time.Date] {
  self.base_.dates()
}

///|
pub fn InterpolatedDefaultDensityCurve::data(
  self : InterpolatedDefaultDensityCurve,
) -> Array[Double] {
  self.base_.curve.data().copy()
}

///|
pub fn InterpolatedDefaultDensityCurve::default_densities(
  self : InterpolatedDefaultDensityCurve,
) -> Array[Double] {
  self.data()
}

///|
pub fn InterpolatedDefaultDensityCurve::nodes(
  self : InterpolatedDefaultDensityCurve,
) -> Array[(@time.Date, Double)] {
  let dates = self.base_.dates_
  let data = self.base_.curve.data()
  Array::makei(dates.length(), i => (dates[i], data[i]))
}
