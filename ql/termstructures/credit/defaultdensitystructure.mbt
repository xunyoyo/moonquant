// Ported from QuantLib v1.44 ql/termstructures/credit/defaultdensitystructure.hpp.
// Ported from QuantLib v1.44 ql/termstructures/credit/defaultdensitystructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Chris Kenyon
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2008 StatPro Italia srl

///|
/// State shared by default-density term structures.
pub struct DefaultDensityStructureBase {
  priv probability_base_ : DefaultProbabilityTermStructureBase
}

///|
pub(open) trait DefaultDensityStructure: DefaultProbabilityTermStructure {
  fn default_density_base(Self) -> DefaultDensityStructureBase
  fn default_base(Self) -> DefaultProbabilityTermStructureBase = _
  /// Implement DefaultProbabilityTermStructure::survival_probability_impl by
  /// delegating to DefaultDensityStructure::integrated_survival_probability_from_density.
  /// Implementations must override the parent default_density_impl slot.
  fn integrated_survival_probability_from_density(Self, Double) -> Double raise @base.QlError = _
}

///|
pub fn DefaultDensityStructureBase::new(
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> DefaultDensityStructureBase raise @base.QlError {
  {
    probability_base_: DefaultProbabilityTermStructureBase::new(
      day_counter?,
      jumps?,
      jump_dates?,
    ),
  }
}

///|
pub fn DefaultDensityStructureBase::with_reference_date(
  reference_date : @time.Date,
  calendar? : @time.Calendar,
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> DefaultDensityStructureBase raise @base.QlError {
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
pub fn DefaultDensityStructureBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> DefaultDensityStructureBase raise @base.QlError {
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
pub fn DefaultDensityStructureBase::default_base(
  self : DefaultDensityStructureBase,
) -> DefaultProbabilityTermStructureBase {
  self.probability_base_
}

///|
impl DefaultDensityStructure with fn default_base(self) {
  self.default_density_base().default_base()
}

///|
impl DefaultDensityStructure with fn integrated_survival_probability_from_density(
  self,
  time,
) raise @base.QlError {
  let integral = @integrals.GaussChebyshevIntegration::new(48)
  let nodes = @integrals.QuadratureRule::x(integral)
  let weights = @integrals.QuadratureRule::weights(integral)
  let mut value = 0.0
  let mut index = 47
  while index >= 0 {
    let x = nodes[index]
    let argument = (x + 1.0) * time / 2.0
    value += weights[index] *
      DefaultProbabilityTermStructure::default_density_impl(self, argument)
    index -= 1
  }
  let probability = 1.0 - value * time / 2.0
  probability.max(0.0)
}
