// Ported from QuantLib v1.44 ql/termstructures/credit/probabilitytraits.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2016 Jose Aparicio
// Copyright (C) 2008 Chris Kenyon
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2008 StatPro Italia srl
// Copyright (C) 2009, 2011 Ferdinando Ametrano

///|
const AVERAGE_HAZARD_RATE : Double = 0.01

///|
const MAX_HAZARD_RATE : Double = 1.0

///|
/// Curve data read by the C++ templated probability bootstrap hooks.
pub(open) trait ProbabilityBootstrapCurve: DefaultProbabilityTermStructure {
  fn data(Self) -> Array[Double]
  fn dates(Self) -> Array[@time.Date]
  fn times(Self) -> Array[Double]
}

///|
/// C++ `SurvivalProbability::curve<Interpolator>::type`.
pub type SurvivalProbabilityCurve = InterpolatedSurvivalProbabilityCurve

///|
/// C++ `HazardRate::curve<Interpolator>::type`.
pub type HazardRateCurve = InterpolatedHazardRateCurve

///|
/// C++ `DefaultDensity::curve<Interpolator>::type`.
pub type DefaultDensityCurve = InterpolatedDefaultDensityCurve

///|
/// The common C++ `helper` alias for all three probability bootstrap traits.
pub type DefaultProbabilityBootstrapHelper = &@termstructures.BootstrapHelper

///|
pub impl ProbabilityBootstrapCurve for InterpolatedSurvivalProbabilityCurve with fn data(
  self,
) {
  InterpolatedSurvivalProbabilityCurve::data(self)
}

///|
pub impl ProbabilityBootstrapCurve for InterpolatedSurvivalProbabilityCurve with fn dates(
  self,
) {
  InterpolatedSurvivalProbabilityCurve::dates(self)
}

///|
pub impl ProbabilityBootstrapCurve for InterpolatedSurvivalProbabilityCurve with fn times(
  self,
) {
  InterpolatedSurvivalProbabilityCurve::times(self)
}

///|
pub impl ProbabilityBootstrapCurve for InterpolatedHazardRateCurve with fn data(
  self,
) {
  InterpolatedHazardRateCurve::data(self)
}

///|
pub impl ProbabilityBootstrapCurve for InterpolatedHazardRateCurve with fn dates(
  self,
) {
  InterpolatedHazardRateCurve::dates(self)
}

///|
pub impl ProbabilityBootstrapCurve for InterpolatedHazardRateCurve with fn times(
  self,
) {
  InterpolatedHazardRateCurve::times(self)
}

///|
pub impl ProbabilityBootstrapCurve for InterpolatedDefaultDensityCurve with fn data(
  self,
) {
  InterpolatedDefaultDensityCurve::data(self)
}

///|
pub impl ProbabilityBootstrapCurve for InterpolatedDefaultDensityCurve with fn dates(
  self,
) {
  InterpolatedDefaultDensityCurve::dates(self)
}

///|
pub impl ProbabilityBootstrapCurve for InterpolatedDefaultDensityCurve with fn times(
  self,
) {
  InterpolatedDefaultDensityCurve::times(self)
}

///|
/// Bootstrap policy for curves of survival probabilities.
pub struct SurvivalProbability(Unit)

///|
pub fn SurvivalProbability::initial_date(
  curve : &DefaultProbabilityTermStructure,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::reference_date(curve)
}

///|
pub fn SurvivalProbability::initial_value(
  _curve : &DefaultProbabilityTermStructure,
) -> Double {
  1.0
}

///|
pub fn SurvivalProbability::guess(
  i : Int32,
  curve : &ProbabilityBootstrapCurve,
  valid_data : Bool,
  _first_alive_helper : Int32,
) -> Double raise @base.QlError {
  if valid_data {
    return curve.data()[i]
  }
  if i == 1 {
    return 1.0 / (1.0 + AVERAGE_HAZARD_RATE * 0.25)
  }
  let date = curve.dates()[i]
  DefaultProbabilityTermStructure::survival_probability(
    curve,
    date,
    extrapolate=true,
  )
}

///|
pub fn SurvivalProbability::min_value_after(
  i : Int32,
  curve : &ProbabilityBootstrapCurve,
  valid_data : Bool,
  _first_alive_helper : Int32,
) -> Double {
  if valid_data {
    let data = curve.data()
    return data[data.length() - 1] / 2.0
  }
  let times = curve.times()
  let dt = times[i] - times[i - 1]
  curve.data()[i - 1] * @core_math.exp(-MAX_HAZARD_RATE * dt)
}

///|
pub fn SurvivalProbability::max_value_after(
  i : Int32,
  curve : &ProbabilityBootstrapCurve,
  _valid_data : Bool,
  _first_alive_helper : Int32,
) -> Double {
  curve.data()[i - 1]
}

///|
pub fn SurvivalProbability::update_guess(
  data : Array[Double],
  probability : Double,
  i : Int32,
) -> Unit {
  data[i] = probability
}

///|
pub fn SurvivalProbability::max_iterations() -> Int32 {
  50
}

///|
/// Bootstrap policy for curves of hazard rates.
pub struct HazardRate(Unit)

///|
pub fn HazardRate::initial_date(
  curve : &DefaultProbabilityTermStructure,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::reference_date(curve)
}

///|
pub fn HazardRate::initial_value(
  _curve : &DefaultProbabilityTermStructure,
) -> Double {
  AVERAGE_HAZARD_RATE
}

///|
pub fn HazardRate::guess(
  i : Int32,
  curve : &ProbabilityBootstrapCurve,
  valid_data : Bool,
  _first_alive_helper : Int32,
) -> Double raise @base.QlError {
  if valid_data {
    return curve.data()[i]
  }
  if i == 1 {
    return AVERAGE_HAZARD_RATE
  }
  let date = curve.dates()[i]
  DefaultProbabilityTermStructure::hazard_rate(curve, date, extrapolate=true)
}

///|
pub fn HazardRate::min_value_after(
  _i : Int32,
  curve : &ProbabilityBootstrapCurve,
  valid_data : Bool,
  _first_alive_helper : Int32,
) -> Double {
  if valid_data {
    let data = curve.data()
    let mut minimum = data[0]
    for i in 1..<data.length() {
      if data[i] < minimum {
        minimum = data[i]
      }
    }
    return minimum / 2.0
  }
  @base.QL_EPSILON
}

///|
pub fn HazardRate::max_value_after(
  _i : Int32,
  curve : &ProbabilityBootstrapCurve,
  valid_data : Bool,
  _first_alive_helper : Int32,
) -> Double {
  if valid_data {
    let data = curve.data()
    let mut maximum = data[0]
    for i in 1..<data.length() {
      if maximum < data[i] {
        maximum = data[i]
      }
    }
    return maximum * 2.0
  }
  MAX_HAZARD_RATE
}

///|
pub fn HazardRate::update_guess(
  data : Array[Double],
  rate : Double,
  i : Int32,
) -> Unit {
  data[i] = rate
  if i == 1 {
    data[0] = rate
  }
}

///|
pub fn HazardRate::max_iterations() -> Int32 {
  30
}

///|
/// Bootstrap policy for curves of default densities.
pub struct DefaultDensity(Unit)

///|
pub fn DefaultDensity::initial_date(
  curve : &DefaultProbabilityTermStructure,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::reference_date(curve)
}

///|
pub fn DefaultDensity::initial_value(
  _curve : &DefaultProbabilityTermStructure,
) -> Double {
  AVERAGE_HAZARD_RATE
}

///|
pub fn DefaultDensity::guess(
  i : Int32,
  curve : &ProbabilityBootstrapCurve,
  valid_data : Bool,
  _first_alive_helper : Int32,
) -> Double raise @base.QlError {
  if valid_data {
    return curve.data()[i]
  }
  if i == 1 {
    return AVERAGE_HAZARD_RATE
  }
  let date = curve.dates()[i]
  DefaultProbabilityTermStructure::default_density(
    curve,
    date,
    extrapolate=true,
  )
}

///|
pub fn DefaultDensity::min_value_after(
  i : Int32,
  curve : &ProbabilityBootstrapCurve,
  valid_data : Bool,
  first_alive_helper : Int32,
) -> Double {
  HazardRate::min_value_after(i, curve, valid_data, first_alive_helper)
}

///|
pub fn DefaultDensity::max_value_after(
  i : Int32,
  curve : &ProbabilityBootstrapCurve,
  valid_data : Bool,
  first_alive_helper : Int32,
) -> Double {
  HazardRate::max_value_after(i, curve, valid_data, first_alive_helper)
}

///|
pub fn DefaultDensity::update_guess(
  data : Array[Double],
  density : Double,
  i : Int32,
) -> Unit {
  HazardRate::update_guess(data, density, i)
}

///|
pub fn DefaultDensity::max_iterations() -> Int32 {
  30
}
