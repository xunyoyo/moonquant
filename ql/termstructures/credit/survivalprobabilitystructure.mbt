// Ported from QuantLib v1.44 ql/termstructures/credit/survivalprobabilitystructure.hpp.
// Ported from QuantLib v1.44 ql/termstructures/credit/survivalprobabilitystructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Ferdinando Ametrano

///|
/// State shared by survival-probability term structures.
pub struct SurvivalProbabilityStructureBase {
  priv probability_base_ : DefaultProbabilityTermStructureBase
}

///|
pub(open) trait SurvivalProbabilityStructure: DefaultProbabilityTermStructure {
  fn survival_probability_base(Self) -> SurvivalProbabilityStructureBase
  fn default_base(Self) -> DefaultProbabilityTermStructureBase = _
  /// Implement DefaultProbabilityTermStructure::default_density_impl by
  /// delegating to SurvivalProbabilityStructure::numerical_default_density.
  /// Protected C++ numerical default-density implementation.
  fn numerical_default_density(Self, Double) -> Double raise @base.QlError = _
}

///|
pub fn SurvivalProbabilityStructureBase::new(
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> SurvivalProbabilityStructureBase raise @base.QlError {
  {
    probability_base_: DefaultProbabilityTermStructureBase::new(
      day_counter?,
      jumps?,
      jump_dates?,
    ),
  }
}

///|
pub fn SurvivalProbabilityStructureBase::with_reference_date(
  reference_date : @time.Date,
  calendar? : @time.Calendar,
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> SurvivalProbabilityStructureBase raise @base.QlError {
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
pub fn SurvivalProbabilityStructureBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> SurvivalProbabilityStructureBase raise @base.QlError {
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
pub fn SurvivalProbabilityStructureBase::default_base(
  self : SurvivalProbabilityStructureBase,
) -> DefaultProbabilityTermStructureBase {
  self.probability_base_
}

///|
impl SurvivalProbabilityStructure with fn default_base(self) {
  self.survival_probability_base().default_base()
}

///|
impl SurvivalProbabilityStructure with fn numerical_default_density(self, time) raise @base.QlError {
  let dt = 0.0001
  let time1 = (time - dt).max(0.0)
  let time2 = time + dt
  let probability1 = DefaultProbabilityTermStructure::survival_probability_impl(
    self, time1,
  )
  let probability2 = DefaultProbabilityTermStructure::survival_probability_impl(
    self, time2,
  )
  (probability1 - probability2) / (time2 - time1)
}
