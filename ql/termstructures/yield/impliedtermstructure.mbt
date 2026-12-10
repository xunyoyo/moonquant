// Ported from QuantLib v1.44 ql/termstructures/yield/impliedtermstructure.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2008 StatPro Italia srl

///|
/// Reanchors discounts at a fixed or moving reference date.
pub struct ImpliedTermStructure {
  priv derived_base_ : DerivedYieldTermStructureBase
  priv mut anchor_ : ImpliedDiscountAnchor?
}

///|
priv struct ImpliedDiscountAnchor {
  revision : UInt64
  time : Double
  discount : Double
}

///|
pub fn ImpliedTermStructure::new(
  original_curve : @observe.Handle[&YieldTermStructure],
  reference_date : @time.Date,
) -> ImpliedTermStructure raise @base.QlError {
  let yield_base = YieldTermStructureBase::with_reference_date(reference_date)
  {
    derived_base_: DerivedYieldTermStructureBase::create(
      original_curve, yield_base,
    ),
    anchor_: None,
  }
}

///|
pub fn ImpliedTermStructure::with_settlement_days(
  original_curve : @observe.Handle[&YieldTermStructure],
  settlement_days : Int32,
  calendar : @time.Calendar,
) -> ImpliedTermStructure raise @base.QlError {
  let yield_base = YieldTermStructureBase::with_settlement_days(
    settlement_days, calendar,
  )
  {
    derived_base_: DerivedYieldTermStructureBase::create(
      original_curve, yield_base,
    ),
    anchor_: None,
  }
}

///|
pub fn ImpliedTermStructure::max_date_checked(
  self : ImpliedTermStructure,
) -> @time.Date raise @base.QlError {
  max_date_checked(self)
}

///|
pub fn ImpliedTermStructure::day_counter_checked(
  self : ImpliedTermStructure,
) -> @time.DayCounter raise @base.QlError {
  DerivedYieldTermStructure::day_counter(self)
}

///|
fn ImpliedTermStructure::update(self : ImpliedTermStructure) -> Unit {
  self.anchor_ = None
  self.derived_base_.update_yield(self)
}

///|
pub impl DerivedYieldTermStructure for ImpliedTermStructure with fn update(self) {
  self.update()
}

///|
pub impl @curvebase.TermStructure for ImpliedTermStructure with fn max_time(
  self,
) raise {
  @curvebase.TermStructure::time_from_reference(self, self.max_date_checked())
}

///|
pub impl YieldTermStructure for ImpliedTermStructure with fn discount_impl(
  self,
  time,
) raise {
  let original = self.derived_base_.original_curve().get()
  // Pull the observer revision before reusing the anchor (K0046).
  let revision = @observe.Observable::node(self).verify()
  let anchor = match self.anchor_ {
    Some(anchor) if anchor.revision == revision => anchor
    _ => {
      let reference_date = @curvebase.TermStructure::reference_date(self)
      let reference_time = self
        .day_counter_checked()
        .year_fraction(
          @curvebase.TermStructure::reference_date(original),
          reference_date,
        )
      let discount = YieldTermStructure::discount(
        original,
        reference_date,
        extrapolate=true,
      )
      let anchor = { revision, time: reference_time, discount, }
      self.anchor_ = Some(anchor)
      anchor
    }
  }
  YieldTermStructure::discount_time(
    original,
    time + anchor.time,
    extrapolate=true,
  ) /
  anchor.discount
}

///|
pub impl @observe.Observable for ImpliedTermStructure with fn node(self) {
  self.derived_base_.yield_base_.term_structure().node
}

///|
pub impl @curvebase.TermStructure for ImpliedTermStructure with fn base(self) {
  self.derived_base_.term_structure()
}

///|
pub impl @curvebase.TermStructure for ImpliedTermStructure with fn max_date(
  self,
) {
  DerivedYieldTermStructure::max_date(self)
}

///|
pub impl @curvebase.TermStructure for ImpliedTermStructure with fn day_counter(
  self,
) {
  derived_term_structure_day_counter(self)
}

///|
pub impl @curvebase.TermStructure for ImpliedTermStructure with fn update(self) {
  self.update()
}

///|
pub impl YieldTermStructure for ImpliedTermStructure with fn yield_base(self) {
  self.derived_base_.yield_base_
}

///|
pub impl YieldTermStructure for ImpliedTermStructure with fn update(self) {
  self.update()
}

///|
pub impl DerivedYieldTermStructure for ImpliedTermStructure with fn derived_base(
  self,
) {
  self.derived_base_
}

///|
pub impl @curvebase.TermStructure for ImpliedTermStructure with fn publish_self(
  self,
) {
  publish_yield_term_structure(self)
}
