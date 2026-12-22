// Ported from QuantLib v1.44 ql/termstructures/credit/interpolatedsurvivalprobabilitycurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Ferdinando Ametrano

///|
pub struct InterpolatedSurvivalProbabilityCurveBase {
  priv survival_base_ : SurvivalProbabilityStructureBase
  priv curve : @termstructures.InterpolatedCurveBase
  priv mut dates_ : Array[@time.Date]
}

///|
pub struct InterpolatedSurvivalProbabilityCurve {
  priv base_ : InterpolatedSurvivalProbabilityCurveBase
}

///|
fn survival_probability_curve_factory() -> @interpolations.InterpolationFactory {
  @interpolations.InterpolationFactory::with_update_flag(
    (times, probabilities, update) => {
      @interpolations.Linear::interpolate(times, probabilities, update~)
    },
    kind=@interpolations.InterpolationKind::LinearKind,
  )
}

///|
pub fn InterpolatedSurvivalProbabilityCurveBase::new(
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedSurvivalProbabilityCurveBase raise @base.QlError {
  {
    survival_base_: SurvivalProbabilityStructureBase::new(
      day_counter?,
      jumps?,
      jump_dates?,
    ),
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(survival_probability_curve_factory()),
    ),
    dates_: [],
  }
}

///|
pub fn InterpolatedSurvivalProbabilityCurveBase::with_reference_date(
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedSurvivalProbabilityCurveBase raise @base.QlError {
  {
    survival_base_: SurvivalProbabilityStructureBase::with_reference_date(
      reference_date,
      day_counter~,
      jumps?,
      jump_dates?,
    ),
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(survival_probability_curve_factory()),
    ),
    dates_: [],
  }
}

///|
pub fn InterpolatedSurvivalProbabilityCurveBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedSurvivalProbabilityCurveBase raise @base.QlError {
  {
    survival_base_: SurvivalProbabilityStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      day_counter~,
      jumps?,
      jump_dates?,
    ),
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(survival_probability_curve_factory()),
    ),
    dates_: [],
  }
}

///|
pub fn InterpolatedSurvivalProbabilityCurveBase::survival_base(
  self : InterpolatedSurvivalProbabilityCurveBase,
) -> SurvivalProbabilityStructureBase {
  self.survival_base_
}

///|
pub fn InterpolatedSurvivalProbabilityCurveBase::curve_base(
  self : InterpolatedSurvivalProbabilityCurveBase,
) -> @termstructures.InterpolatedCurveBase {
  self.curve
}

///|
pub fn InterpolatedSurvivalProbabilityCurveBase::dates(
  self : InterpolatedSurvivalProbabilityCurveBase,
) -> Array[@time.Date] {
  self.dates_.copy()
}

///|
pub fn InterpolatedSurvivalProbabilityCurveBase::set_dates(
  self : InterpolatedSurvivalProbabilityCurveBase,
  dates : Array[@time.Date],
) -> Unit {
  self.dates_ = dates.copy()
}

///|
pub fn InterpolatedSurvivalProbabilityCurve::new(
  dates : Array[@time.Date],
  survival_probabilities : Array[Double],
  day_counter : @time.DayCounter,
  calendar? : @time.Calendar,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedSurvivalProbabilityCurve raise @base.QlError {
  @base.ql_require(dates.length() > 0, "not enough input dates given")
  @base.ql_require(
    survival_probabilities.length() == dates.length(),
    "dates/data count mismatch",
  )
  @base.ql_require(
    survival_probabilities[0] == 1.0,
    "the first probability must be == 1.0 to flag the corresponding date as reference date",
  )
  for i in 1..<survival_probabilities.length() {
    @base.ql_require(survival_probabilities[i] > 0.0, "negative probability")
    @base.ql_require(
      survival_probabilities[i] <= survival_probabilities[i - 1],
      "negative hazard rate implied by survival probabilities",
    )
  }
  let survival_base = SurvivalProbabilityStructureBase::with_reference_date(
    dates[0],
    calendar?,
    day_counter~,
    jumps?,
    jump_dates?,
  )
  let curve = @termstructures.InterpolatedCurveBase::new(
    [],
    survival_probabilities.copy(),
    interpolator.unwrap_or(survival_probability_curve_factory()),
  )
  curve.setup_times(dates, dates[0], day_counter)
  curve.setup_interpolation()
  { base_: { survival_base_: survival_base, curve, dates_: dates.copy(), }, }
}

///|
pub impl @observe.Observable for InterpolatedSurvivalProbabilityCurve with fn node(
  self,
) {
  self.base_.survival_base_.default_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for InterpolatedSurvivalProbabilityCurve with fn publish_self(
  self,
) {
  publish_default_probability_term_structure(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedSurvivalProbabilityCurve with fn base(
  self,
) {
  self.base_.survival_base_.default_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for InterpolatedSurvivalProbabilityCurve with fn max_date(
  self,
) {
  self.base_.dates_[self.base_.dates_.length() - 1]
}

///|
pub impl SurvivalProbabilityStructure for InterpolatedSurvivalProbabilityCurve with fn survival_probability_base(
  self,
) {
  self.base_.survival_base_
}

///|
pub impl DefaultProbabilityTermStructure for InterpolatedSurvivalProbabilityCurve with fn default_base(
  self,
) {
  self.base_.survival_base_.default_base()
}

///|
pub impl DefaultProbabilityTermStructure for InterpolatedSurvivalProbabilityCurve with fn curve_description(
  self,
) {
  Some(
    DefaultCurveDescription::SurvivalProbabilityCurve(
      self.base_.curve_base().interpolator().kind(),
      self.dates(),
    ),
  )
}

///|
pub impl DefaultProbabilityTermStructure for InterpolatedSurvivalProbabilityCurve with fn survival_probability_impl(
  self,
  time,
) raise @base.QlError {
  let times = self.base_.curve.times()
  let data = self.base_.curve.data()
  let last = times.length() - 1
  let interpolation = self.base_.curve.interpolation()
  if time == times[last] {
    data[last]
  } else if time < times[last] {
    interpolation.call(time, allow_extrapolation=true)
  } else {
    let max_time = times[last]
    let max_probability = data[last]
    let max_hazard = -interpolation.derivative(
        max_time,
        allow_extrapolation=true,
      ) /
      max_probability
    max_probability * @core_math.exp(-max_hazard * (time - max_time))
  }
}

///|
pub impl DefaultProbabilityTermStructure for InterpolatedSurvivalProbabilityCurve with fn default_density_impl(
  self,
  time,
) raise @base.QlError {
  let times = self.base_.curve.times()
  let data = self.base_.curve.data()
  let last = times.length() - 1
  let interpolation = self.base_.curve.interpolation()
  if time <= times[last] {
    -interpolation.derivative(time, allow_extrapolation=true)
  } else {
    let max_time = times[last]
    let max_probability = data[last]
    let max_hazard = -interpolation.derivative(
        max_time,
        allow_extrapolation=true,
      ) /
      max_probability
    max_probability *
    max_hazard *
    @core_math.exp(-max_hazard * (time - max_time))
  }
}

///|
pub fn InterpolatedSurvivalProbabilityCurve::times(
  self : InterpolatedSurvivalProbabilityCurve,
) -> Array[Double] {
  self.base_.curve.times().copy()
}

///|
pub fn InterpolatedSurvivalProbabilityCurve::dates(
  self : InterpolatedSurvivalProbabilityCurve,
) -> Array[@time.Date] {
  self.base_.dates()
}

///|
pub fn InterpolatedSurvivalProbabilityCurve::data(
  self : InterpolatedSurvivalProbabilityCurve,
) -> Array[Double] {
  self.base_.curve.data().copy()
}

///|
pub fn InterpolatedSurvivalProbabilityCurve::survival_probabilities(
  self : InterpolatedSurvivalProbabilityCurve,
) -> Array[Double] {
  self.data()
}

///|
pub fn InterpolatedSurvivalProbabilityCurve::nodes(
  self : InterpolatedSurvivalProbabilityCurve,
) -> Array[(@time.Date, Double)] {
  let dates = self.base_.dates_
  let data = self.base_.curve.data()
  Array::makei(dates.length(), i => (dates[i], data[i]))
}
