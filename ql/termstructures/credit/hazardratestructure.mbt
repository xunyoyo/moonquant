// Ported from QuantLib v1.44 ql/termstructures/credit/hazardratestructure.hpp.
// Ported from QuantLib v1.44 ql/termstructures/credit/hazardratestructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Jose Aparicio
// Copyright (C) 2008 Chris Kenyon
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2008 StatPro Italia srl
// Copyright (C) 2009 Ferdinando Ametrano

///|
/// State shared by hazard-rate term structures.
pub struct HazardRateStructureBase {
  priv probability_base_ : DefaultProbabilityTermStructureBase
}

///|
pub(open) trait HazardRateStructure: DefaultProbabilityTermStructure {
  fn hazard_rate_base(Self) -> HazardRateStructureBase
  fn default_base(Self) -> DefaultProbabilityTermStructureBase = _
  /// Implement DefaultProbabilityTermStructure::survival_probability_impl by
  /// delegating to HazardRateStructure::integrated_survival_probability.
  /// Implement DefaultProbabilityTermStructure::default_density_impl by
  /// delegating to HazardRateStructure::hazard_default_density.
  /// Implementations must override the parent hazard_rate_impl slot.
  fn integrated_survival_probability(Self, Double) -> Double raise @base.QlError = _
  /// Protected C++ default-density calculation from hazard rate and survival.
  fn hazard_default_density(Self, Double) -> Double raise @base.QlError = _
}

///|
pub fn HazardRateStructureBase::new(
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> HazardRateStructureBase raise @base.QlError {
  {
    probability_base_: DefaultProbabilityTermStructureBase::new(
      day_counter?,
      jumps?,
      jump_dates?,
    ),
  }
}

///|
pub fn HazardRateStructureBase::with_reference_date(
  reference_date : @time.Date,
  calendar? : @time.Calendar,
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> HazardRateStructureBase raise @base.QlError {
  {
    probability_base_: DefaultProbabilityTermStructureBase::with_reference_date(
      reference_date,
      calendar?,
      day_counter?,
      jumps?,
      jump_dates?,
    ),
  }
}

///|
pub fn HazardRateStructureBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> HazardRateStructureBase raise @base.QlError {
  {
    probability_base_: DefaultProbabilityTermStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      day_counter?,
      jumps?,
      jump_dates?,
    ),
  }
}

///|
pub fn HazardRateStructureBase::default_base(
  self : HazardRateStructureBase,
) -> DefaultProbabilityTermStructureBase {
  self.probability_base_
}

///|
impl HazardRateStructure with fn default_base(self) {
  self.hazard_rate_base().default_base()
}

///|
impl HazardRateStructure with fn integrated_survival_probability(self, time) raise @base.QlError {
  let integral = @integrals.GaussChebyshevIntegration::new(48)
  let nodes = @integrals.QuadratureRule::x(integral)
  let weights = @integrals.QuadratureRule::weights(integral)
  let mut value = 0.0
  let mut index = 47
  while index >= 0 {
    let x = nodes[index]
    let argument = (x + 1.0) * time / 2.0
    value += weights[index] *
      DefaultProbabilityTermStructure::hazard_rate_impl(self, argument)
    index -= 1
  }
  @core_math.exp(-value * time / 2.0)
}

///|
impl HazardRateStructure with fn hazard_default_density(self, time) raise @base.QlError {
  DefaultProbabilityTermStructure::hazard_rate_impl(self, time) *
  DefaultProbabilityTermStructure::survival_probability_impl(self, time)
}
