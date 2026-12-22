// Ported from QuantLib v1.44 ql/termstructures/credit/flathazardrate.hpp.
// Ported from QuantLib v1.44 ql/termstructures/credit/flathazardrate.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2008 StatPro Italia srl

///|
pub struct FlatHazardRate {
  priv base_ : HazardRateStructureBase
  priv hazard_rate_ : @observe.Handle[&@quotes.Quote]
}

///|
pub fn FlatHazardRate::with_reference_date(
  reference_date : @time.Date,
  hazard_rate : @quotes.QuoteHandleInput,
  day_counter : @time.DayCounter,
) -> FlatHazardRate raise @base.QlError {
  let base_ = HazardRateStructureBase::with_reference_date(
    reference_date,
    day_counter~,
  )
  let curve = { base_, hazard_rate_: @quotes.handle_from_variant(hazard_rate), }
  base_.default_base().term_structure().node.register_with(
    @observe.Observable::node(curve.hazard_rate_),
  )
  curve
}

///|
pub fn FlatHazardRate::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  hazard_rate : @quotes.QuoteHandleInput,
  day_counter : @time.DayCounter,
) -> FlatHazardRate raise @base.QlError {
  let base_ = HazardRateStructureBase::with_settlement_days(
    settlement_days,
    calendar,
    day_counter~,
  )
  let curve = { base_, hazard_rate_: @quotes.handle_from_variant(hazard_rate), }
  base_.default_base().term_structure().node.register_with(
    @observe.Observable::node(curve.hazard_rate_),
  )
  curve
}

///|
pub impl @observe.Observable for FlatHazardRate with fn node(self) {
  self.base_.default_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for FlatHazardRate with fn base(self) {
  self.base_.default_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for FlatHazardRate with fn max_date(_) {
  @time.Date::max_date()
}

///|
pub impl HazardRateStructure for FlatHazardRate with fn hazard_rate_base(self) {
  self.base_
}

///|
pub impl DefaultProbabilityTermStructure for FlatHazardRate with fn default_base(
  self,
) {
  self.base_.default_base()
}

///|
pub impl DefaultProbabilityTermStructure for FlatHazardRate with fn curve_description(
  _,
) {
  Some(DefaultCurveDescription::FlatHazardRate)
}

///|
pub impl DefaultProbabilityTermStructure for FlatHazardRate with fn hazard_rate_impl(
  self,
  _time,
) raise @base.QlError {
  let quote = self.hazard_rate_.get()
  @quotes.Quote::value(quote)
}

///|
pub impl DefaultProbabilityTermStructure for FlatHazardRate with fn default_density_impl(
  self,
  time,
) raise @base.QlError {
  HazardRateStructure::hazard_default_density(self, time)
}

///|
pub impl DefaultProbabilityTermStructure for FlatHazardRate with fn survival_probability_impl(
  self,
  time,
) raise @base.QlError {
  let quote = self.hazard_rate_.get()
  @core_math.exp(-@quotes.Quote::value(quote) * time)
}
