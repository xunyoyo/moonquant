// Ported from QuantLib v1.44 ql/experimental/credit/interpolatedaffinehazardratecurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Jose Aparicio

///|
pub struct InterpolatedAffineHazardRateCurve {
  priv affine : OneFactorAffineSurvivalStructure
  priv curve : @termstructures.InterpolatedCurveBase
  priv mut dates_ : Array[@time.Date]
}

///|
pub type AffineHazardRateCurve = InterpolatedAffineHazardRateCurve

///|
pub struct AffineHazardRate {}

///|
pub fn AffineHazardRate::initial_date(
  curve : &@credit_ts.DefaultProbabilityTermStructure,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::reference_date(curve)
}

///|
pub fn AffineHazardRate::initial_value(
  _curve : &@credit_ts.DefaultProbabilityTermStructure,
) -> Double {
  0.01
}

///|
pub fn AffineHazardRate::guess(
  index : Int32,
  curve : &@credit_ts.ProbabilityBootstrapCurve,
  valid_data : Bool,
  _first_alive_helper : Int32,
) -> Double raise @base.QlError {
  if valid_data {
    return @credit_ts.ProbabilityBootstrapCurve::data(curve)[index]
  }
  if index == 1 {
    return 0.0001
  }
  let date = @credit_ts.ProbabilityBootstrapCurve::dates(curve)[index]
  @credit_ts.DefaultProbabilityTermStructure::hazard_rate(
    curve,
    date,
    extrapolate=true,
  )
}

///|
pub fn AffineHazardRate::min_value_after(
  _index : Int32,
  curve : &@credit_ts.ProbabilityBootstrapCurve,
  valid_data : Bool,
  _first_alive_helper : Int32,
) -> Double {
  if !valid_data {
    return -1.0
  }
  let data = @credit_ts.ProbabilityBootstrapCurve::data(curve)
  let mut minimum = data[0]
  for value in data {
    minimum = if value < minimum { value } else { minimum }
  }
  minimum / 2.0
}

///|
pub fn AffineHazardRate::max_value_after(
  _index : Int32,
  curve : &@credit_ts.ProbabilityBootstrapCurve,
  valid_data : Bool,
  _first_alive_helper : Int32,
) -> Double {
  if !valid_data {
    return 1.0
  }
  let data = @credit_ts.ProbabilityBootstrapCurve::data(curve)
  let mut maximum = data[0]
  for value in data {
    maximum = if value > maximum { value } else { maximum }
  }
  maximum * 2.0
}

///|
pub fn AffineHazardRate::update_guess(
  data : Array[Double],
  rate : Double,
  index : Int32,
) -> Unit {
  data[index] = rate
  if index == 1 {
    data[0] = rate
  }
}

///|
pub fn AffineHazardRate::max_iterations() -> Int32 {
  30
}

///|
pub fn AffineHazardRate::curve(
  dates : Array[@time.Date],
  hazard_rates : Array[Double],
  day_counter : @time.DayCounter,
  model : &@shortrate.OneFactorAffineModel,
  calendar? : @time.Calendar,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedAffineHazardRateCurve raise @base.QlError {
  InterpolatedAffineHazardRateCurve::new(
    dates,
    hazard_rates,
    day_counter,
    model,
    calendar?,
    jumps?,
    jump_dates?,
    interpolator?,
  )
}

///|
fn affine_hazard_interpolator() -> @interpolations.InterpolationFactory {
  @interpolations.InterpolationFactory::with_update_flag((times, rates, update) => {
    @interpolations.Linear::interpolate(times, rates, update~)
  })
}

///|
pub fn InterpolatedAffineHazardRateCurve::new(
  dates : Array[@time.Date],
  hazard_rates : Array[Double],
  day_counter : @time.DayCounter,
  model : &@shortrate.OneFactorAffineModel,
  calendar? : @time.Calendar,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedAffineHazardRateCurve raise @base.QlError {
  @base.ql_require(dates.length() > 0, "not enough input dates given")
  @base.ql_require(
    hazard_rates.length() == dates.length(),
    "dates/data count mismatch",
  )
  let affine = OneFactorAffineSurvivalStructure::with_reference_date(
    model,
    dates[0],
    calendar?,
    day_counter~,
    jumps?,
    jump_dates?,
  )
  let curve = @termstructures.InterpolatedCurveBase::new(
    [],
    hazard_rates.copy(),
    interpolator.unwrap_or(affine_hazard_interpolator()),
  )
  curve.setup_times(dates, dates[0], day_counter)
  curve.setup_interpolation()
  curve.interpolation().update()
  { affine, curve, dates_: dates.copy(), }
}

///|
/// Storage constructor corresponding to the protected C++ constructor.
pub fn InterpolatedAffineHazardRateCurve::empty(
  day_counter : @time.DayCounter,
  model : &@shortrate.OneFactorAffineModel,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedAffineHazardRateCurve raise @base.QlError {
  {
    affine: OneFactorAffineSurvivalStructure::new(
      model,
      day_counter~,
      jumps?,
      jump_dates?,
    ),
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(affine_hazard_interpolator()),
    ),
    dates_: [],
  }
}

///|
/// Fixed-date storage constructor, protected in C++.
pub fn InterpolatedAffineHazardRateCurve::with_reference_date(
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
  model : &@shortrate.OneFactorAffineModel,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedAffineHazardRateCurve raise @base.QlError {
  {
    affine: OneFactorAffineSurvivalStructure::with_reference_date(
      model,
      reference_date,
      day_counter~,
      jumps?,
      jump_dates?,
    ),
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(affine_hazard_interpolator()),
    ),
    dates_: [],
  }
}

///|
/// Moving-date storage constructor, protected in C++.
pub fn InterpolatedAffineHazardRateCurve::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter : @time.DayCounter,
  model : &@shortrate.OneFactorAffineModel,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedAffineHazardRateCurve raise @base.QlError {
  {
    affine: OneFactorAffineSurvivalStructure::with_settlement_days(
      model,
      settlement_days,
      calendar,
      day_counter~,
      jumps?,
      jump_dates?,
    ),
    curve: @termstructures.InterpolatedCurveBase::empty(
      interpolator.unwrap_or(affine_hazard_interpolator()),
    ),
    dates_: [],
  }
}

///|
/// Access to the protected interpolation state for bootstrapping (K0016).
pub fn InterpolatedAffineHazardRateCurve::curve_base(
  self : InterpolatedAffineHazardRateCurve,
) -> @termstructures.InterpolatedCurveBase {
  self.curve
}

///|
/// Replaces the protected date grid for bootstrapping (K0016).
pub fn InterpolatedAffineHazardRateCurve::set_dates(
  self : InterpolatedAffineHazardRateCurve,
  dates : Array[@time.Date],
) -> Unit {
  self.dates_ = dates.copy()
}

///|
pub fn InterpolatedAffineHazardRateCurve::with_interpolator(
  dates : Array[@time.Date],
  hazard_rates : Array[Double],
  day_counter : @time.DayCounter,
  model : &@shortrate.OneFactorAffineModel,
  interpolator : @interpolations.InterpolationFactory,
) -> InterpolatedAffineHazardRateCurve raise @base.QlError {
  InterpolatedAffineHazardRateCurve::new(
    dates,
    hazard_rates,
    day_counter,
    model,
    interpolator~,
  )
}

///|
pub fn InterpolatedAffineHazardRateCurve::with_calendar_interpolator(
  dates : Array[@time.Date],
  hazard_rates : Array[Double],
  day_counter : @time.DayCounter,
  model : &@shortrate.OneFactorAffineModel,
  calendar : @time.Calendar,
  interpolator : @interpolations.InterpolationFactory,
) -> InterpolatedAffineHazardRateCurve raise @base.QlError {
  InterpolatedAffineHazardRateCurve::new(
    dates,
    hazard_rates,
    day_counter,
    model,
    calendar~,
    interpolator~,
  )
}

///|
pub fn InterpolatedAffineHazardRateCurve::max_date(
  self : InterpolatedAffineHazardRateCurve,
) -> @time.Date {
  self.dates_.last().unwrap_or(Default::default())
}

///|
/// Returns a copy of the C++ const-reference time vector, following K0033.
pub fn InterpolatedAffineHazardRateCurve::times(
  self : InterpolatedAffineHazardRateCurve,
) -> Array[Double] {
  self.curve.times().copy()
}

///|
/// Returns a copy of the C++ const-reference date vector, following K0033.
pub fn InterpolatedAffineHazardRateCurve::dates(
  self : InterpolatedAffineHazardRateCurve,
) -> Array[@time.Date] {
  self.dates_.copy()
}

///|
/// Returns a copy of the C++ const-reference data vector, following K0033.
pub fn InterpolatedAffineHazardRateCurve::data(
  self : InterpolatedAffineHazardRateCurve,
) -> Array[Double] {
  self.curve.data().copy()
}

///|
pub fn InterpolatedAffineHazardRateCurve::hazard_rates(
  self : InterpolatedAffineHazardRateCurve,
) -> Array[Double] {
  self.data()
}

///|
pub fn InterpolatedAffineHazardRateCurve::nodes(
  self : InterpolatedAffineHazardRateCurve,
) -> Array[(@time.Date, Double)] {
  let result = []
  for index in 0..<self.dates_.length() {
    result.push((self.dates_[index], self.curve.data()[index]))
  }
  result
}

///|
pub impl @credit_ts.ProbabilityBootstrapCurve for InterpolatedAffineHazardRateCurve with fn dates(
  self,
) {
  self.dates()
}

///|
pub impl @credit_ts.ProbabilityBootstrapCurve for InterpolatedAffineHazardRateCurve with fn times(
  self,
) {
  self.times()
}

///|
pub impl @credit_ts.ProbabilityBootstrapCurve for InterpolatedAffineHazardRateCurve with fn data(
  self,
) {
  self.data()
}

///|
pub impl @observe.Observable for InterpolatedAffineHazardRateCurve with fn node(
  self,
) {
  @observe.Observable::node(self.affine)
}

///|
pub impl @curvebase.TermStructure for InterpolatedAffineHazardRateCurve with fn base(
  self,
) {
  @curvebase.TermStructure::base(self.affine)
}

///|
pub impl @curvebase.TermStructure for InterpolatedAffineHazardRateCurve with fn max_date(
  self,
) {
  self.max_date()
}

///|
pub impl @curvebase.TermStructure for InterpolatedAffineHazardRateCurve with fn publish_self(
  self,
) {
  @credit_ts.publish_default_probability_term_structure(self)
}

///|
pub impl @credit_ts.HazardRateStructure for InterpolatedAffineHazardRateCurve with fn hazard_rate_base(
  self,
) {
  @credit_ts.HazardRateStructure::hazard_rate_base(self.affine)
}

///|
pub impl @credit_ts.DefaultProbabilityTermStructure for InterpolatedAffineHazardRateCurve with fn default_base(
  self,
) {
  @credit_ts.DefaultProbabilityTermStructure::default_base(self.affine)
}

///|
pub impl @credit_ts.DefaultProbabilityTermStructure for InterpolatedAffineHazardRateCurve with fn hazard_rate_impl(
  self,
  time,
) raise @base.QlError {
  let times = self.curve.times()
  @base.ql_require(
    !times.is_empty(),
    "affine hazard curve has no interpolation nodes",
  )
  let last = times.length() - 1
  if time <= times[last] {
    self.curve.interpolation().call(time, allow_extrapolation=true)
  } else {
    self.curve.data()[last]
  }
}

///|
pub impl @credit_ts.DefaultProbabilityTermStructure for InterpolatedAffineHazardRateCurve with fn survival_probability_impl(
  self,
  time,
) raise @base.QlError {
  let initial_rate = @base.ql_wrap(fn() raise {
    let dynamics = @shortrate.OneFactorModel::dynamics(self.affine.model())
    let process = dynamics.process()
    let x0 = process.x0()
    x0 * x0
  })
  if time == 0.0 {
    return self.affine.discount_bond(0.0, time, initial_rate)
  }
  @core_math.exp(-self.integrated_compensation(time)) *
  self.affine.discount_bond(0.0, time, initial_rate)
}

///|
pub impl @credit_ts.DefaultProbabilityTermStructure for InterpolatedAffineHazardRateCurve with fn default_density_impl(
  self,
  time,
) raise @base.QlError {
  OneFactorAffineSurvival::affine_default_density_impl(self, time)
}

///|
pub impl OneFactorAffineSurvival for InterpolatedAffineHazardRateCurve with fn affine_survival_base(
  self,
) {
  self.affine
}

///|
pub impl OneFactorAffineSurvival for InterpolatedAffineHazardRateCurve with fn conditional_survival_probability_impl(
  self,
  forward_time,
  target_time,
  hazard_rate_value,
) raise @base.QlError {
  @base.ql_require(forward_time <= target_time, "Probability time in the past.")
  if forward_time == 0.0 {
    return @credit_ts.DefaultProbabilityTermStructure::survival_probability_impl(
      self, target_time,
    )
  }
  if forward_time == target_time {
    return 1.0
  }
  let integral_forward = self.integrated_compensation(forward_time)
  let integral_target = self.integrated_compensation(target_time)
  @core_math.exp(-(integral_target - integral_forward)) *
  self.affine.discount_bond(forward_time, target_time, hazard_rate_value)
}

///|
fn InterpolatedAffineHazardRateCurve::integrated_compensation(
  self : InterpolatedAffineHazardRateCurve,
  time : Double,
) -> Double raise @base.QlError {
  let times = self.curve.times()
  @base.ql_require(
    !times.is_empty(),
    "affine hazard curve has no interpolation nodes",
  )
  let last = times.length() - 1
  let interpolation = self.curve.interpolation()
  if time <= times[last] {
    interpolation.primitive(time, allow_extrapolation=true)
  } else {
    interpolation.primitive(times[last], allow_extrapolation=true) +
    self.curve.data()[last] * (time - times[last])
  }
}
