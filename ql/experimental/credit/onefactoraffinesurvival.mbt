// Ported from QuantLib v1.44 ql/experimental/credit/onefactoraffinesurvival.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Jose Aparicio

///|
pub struct OneFactorAffineSurvivalStructure {
  priv base_ : @credit_ts.HazardRateStructureBase
  priv model_ : &@shortrate.OneFactorAffineModel
}

///|
/// Derived curves can override the conditional calculation and the
/// default-probability implementation slots independently.
pub(open) trait OneFactorAffineSurvival: @credit_ts.HazardRateStructure {
  fn affine_survival_base(Self) -> OneFactorAffineSurvivalStructure
  /// Delegate the parent hazard_rate_time slot to this range-checked query.
  fn affine_hazard_rate_time(Self, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  /// Delegate the parent survival_probability_impl slot to this model formula.
  fn affine_survival_probability_impl(Self, Double) -> Double raise @base.QlError = _
  /// Delegate the parent default_density_impl slot to this model formula.
  fn affine_default_density_impl(Self, Double) -> Double raise @base.QlError = _
  fn conditional_survival_probability_impl(Self, Double, Double, Double) -> Double raise @base.QlError = _
  fn conditional_survival_probability(
    Self,
    @time.Date,
    @time.Date,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn conditional_survival_probability_time(
    Self,
    Double,
    Double,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
}

///|
pub fn OneFactorAffineSurvivalStructure::new(
  model : &@shortrate.OneFactorAffineModel,
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> OneFactorAffineSurvivalStructure raise @base.QlError {
  {
    base_: @credit_ts.HazardRateStructureBase::new(
      day_counter?,
      jumps?,
      jump_dates?,
    ),
    model_: model,
  }
}

///|
pub fn OneFactorAffineSurvivalStructure::with_reference_date(
  model : &@shortrate.OneFactorAffineModel,
  reference_date : @time.Date,
  calendar? : @time.Calendar,
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> OneFactorAffineSurvivalStructure raise @base.QlError {
  // The C++ fixed-date constructor forwards an empty calendar.
  ignore(calendar)
  {
    base_: @credit_ts.HazardRateStructureBase::with_reference_date(
      reference_date,
      day_counter?,
      jumps?,
      jump_dates?,
    ),
    model_: model,
  }
}

///|
pub fn OneFactorAffineSurvivalStructure::with_settlement_days(
  model : &@shortrate.OneFactorAffineModel,
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> OneFactorAffineSurvivalStructure raise @base.QlError {
  {
    base_: @credit_ts.HazardRateStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      day_counter?,
      jumps?,
      jump_dates?,
    ),
    model_: model,
  }
}

///|
/// Stochastic intensity model, protected in C++.
pub fn OneFactorAffineSurvivalStructure::model(
  self : OneFactorAffineSurvivalStructure,
) -> &@shortrate.OneFactorAffineModel {
  self.model_
}

///|
fn OneFactorAffineSurvivalStructure::initial_hazard_rate(
  self : OneFactorAffineSurvivalStructure,
) -> Double raise @base.QlError {
  // Narrow model errors at the probability term structure boundary (K0057).
  @base.ql_wrap(fn() raise {
    let dynamics = @shortrate.OneFactorModel::dynamics(self.model_)
    dynamics.short_rate(0.0, dynamics.process().x0())
  })
}

///|
fn OneFactorAffineSurvivalStructure::discount_bond(
  self : OneFactorAffineSurvivalStructure,
  forward_time : Double,
  target_time : Double,
  hazard_rate_value : Double,
) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise {
    @shortrate.OneFactorAffineModel::affine_discount_bond_rate(
      self.model_,
      forward_time,
      target_time,
      hazard_rate_value,
    )
  })
}

///|
impl OneFactorAffineSurvival with fn conditional_survival_probability_impl(
  self,
  forward_time,
  target_time,
  hazard_rate_value,
) raise @base.QlError {
  self
  .affine_survival_base()
  .discount_bond(forward_time, target_time, hazard_rate_value)
}

///|
impl OneFactorAffineSurvival with fn conditional_survival_probability_time(
  self,
  forward_time,
  target_time,
  hazard_rate_value,
  extrapolate?,
) raise @base.QlError {
  let base = @curvebase.TermStructure::base(self)
  let extrapolate = extrapolate.unwrap_or(false)
  base.check_range_time(self, forward_time, extrapolate)
  base.check_range_time(self, target_time, extrapolate)
  self.conditional_survival_probability_impl(
    forward_time, target_time, hazard_rate_value,
  )
}

///|
impl OneFactorAffineSurvival with fn conditional_survival_probability(
  self,
  forward_date,
  target_date,
  hazard_rate_value,
  extrapolate?,
) raise @base.QlError {
  self.conditional_survival_probability_time(
    @curvebase.TermStructure::time_from_reference(self, forward_date),
    @curvebase.TermStructure::time_from_reference(self, target_date),
    hazard_rate_value,
    extrapolate?,
  )
}

///|
pub fn OneFactorAffineSurvivalStructure::conditional_survival_probability_time(
  self : OneFactorAffineSurvivalStructure,
  forward_time : Double,
  target_time : Double,
  hazard_rate_value : Double,
  extrapolate? : Bool,
) -> Double raise @base.QlError {
  OneFactorAffineSurvival::conditional_survival_probability_time(
    self,
    forward_time,
    target_time,
    hazard_rate_value,
    extrapolate?,
  )
}

///|
pub fn OneFactorAffineSurvivalStructure::conditional_survival_probability(
  self : OneFactorAffineSurvivalStructure,
  forward_date : @time.Date,
  target_date : @time.Date,
  hazard_rate_value : Double,
  extrapolate? : Bool,
) -> Double raise @base.QlError {
  OneFactorAffineSurvival::conditional_survival_probability(
    self,
    forward_date,
    target_date,
    hazard_rate_value,
    extrapolate?,
  )
}

///|
pub impl @observe.Observable for OneFactorAffineSurvivalStructure with fn node(
  self,
) {
  self.base_.default_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for OneFactorAffineSurvivalStructure with fn base(
  self,
) {
  self.base_.default_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for OneFactorAffineSurvivalStructure with fn max_date(
  _,
) {
  @time.Date::max_date()
}

///|
pub impl @curvebase.TermStructure for OneFactorAffineSurvivalStructure with fn publish_self(
  self,
) {
  @credit_ts.publish_default_probability_term_structure(self)
}

///|
pub impl @credit_ts.HazardRateStructure for OneFactorAffineSurvivalStructure with fn hazard_rate_base(
  self,
) {
  self.base_
}

///|
pub impl @credit_ts.DefaultProbabilityTermStructure for OneFactorAffineSurvivalStructure with fn default_base(
  self,
) {
  self.base_.default_base()
}

///|
pub impl @credit_ts.DefaultProbabilityTermStructure for OneFactorAffineSurvivalStructure with fn hazard_rate_impl(
  _,
  _,
) {
  0.0
}

///|
pub impl @credit_ts.DefaultProbabilityTermStructure for OneFactorAffineSurvivalStructure with fn hazard_rate_time(
  self,
  time,
  extrapolate?,
) raise @base.QlError {
  OneFactorAffineSurvival::affine_hazard_rate_time(self, time, extrapolate?)
}

///|
pub impl @credit_ts.DefaultProbabilityTermStructure for OneFactorAffineSurvivalStructure with fn survival_probability_impl(
  self,
  time,
) raise @base.QlError {
  OneFactorAffineSurvival::affine_survival_probability_impl(self, time)
}

///|
pub impl @credit_ts.DefaultProbabilityTermStructure for OneFactorAffineSurvivalStructure with fn default_density_impl(
  self,
  time,
) raise @base.QlError {
  OneFactorAffineSurvival::affine_default_density_impl(self, time)
}

///|
impl OneFactorAffineSurvival with fn affine_hazard_rate_time(
  self,
  time,
  extrapolate?,
) raise @base.QlError {
  @curvebase.TermStructure::base(self).check_range_time(
    self,
    time,
    extrapolate.unwrap_or(false),
  )
  @credit_ts.DefaultProbabilityTermStructure::hazard_rate_impl(self, time)
}

///|
impl OneFactorAffineSurvival with fn affine_survival_probability_impl(
  self,
  time,
) raise @base.QlError {
  let affine = self.affine_survival_base()
  affine.discount_bond(0.0, time, affine.initial_hazard_rate())
}

///|
impl OneFactorAffineSurvival with fn affine_default_density_impl(self, time) raise @base.QlError {
  let affine = self.affine_survival_base()
  let initial_rate = affine.initial_hazard_rate()
  let hazard = @credit_ts.DefaultProbabilityTermStructure::hazard_rate_impl(
    self, time,
  )
  let survival = @credit_ts.DefaultProbabilityTermStructure::survival_probability_impl(
    self, time,
  )
  hazard * survival / affine.discount_bond(0.0, time, initial_rate)
}

///|
pub impl OneFactorAffineSurvival for OneFactorAffineSurvivalStructure with fn affine_survival_base(
  self,
) {
  self
}
