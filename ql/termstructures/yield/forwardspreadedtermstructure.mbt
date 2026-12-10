// Ported from QuantLib v1.44 ql/termstructures/yield/forwardspreadedtermstructure.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2008 StatPro Italia srl

///|
/// Adds a constant spread to the original instantaneous forward rates.
pub struct ForwardSpreadedTermStructure {
  priv derived_base_ : DerivedYieldTermStructureBase
  priv zero_base_ : ZeroYieldStructureBase
  priv spread_ : @observe.Handle[&@quotes.Quote]
}

///|
pub fn ForwardSpreadedTermStructure::new(
  original_curve : @observe.Handle[&YieldTermStructure],
  spread : @observe.Handle[&@quotes.Quote],
) -> ForwardSpreadedTermStructure raise @base.QlError {
  let (derived_base, zero_base) = new_derived_zero_curve(original_curve)
  derived_base.observe_quote(spread)
  { derived_base_: derived_base, zero_base_: zero_base, spread_: spread, }
}

///|
fn new_derived_zero_curve(
  original_curve : @observe.Handle[&YieldTermStructure],
) -> (DerivedYieldTermStructureBase, ZeroYieldStructureBase) raise @base.QlError {
  let zero_base = ZeroYieldStructureBase::new()
  let derived_base = DerivedYieldTermStructureBase::create(
    original_curve,
    zero_base.yield_base(),
  )
  (derived_base, zero_base)
}

///|
fn DerivedYieldTermStructureBase::observe_quote(
  self : DerivedYieldTermStructureBase,
  quote : @observe.Handle[&@quotes.Quote],
) -> Unit raise @base.QlError {
  self.yield_base_.term_structure().node.register_with(
    @observe.Observable::node(quote),
  )
}

///|
pub fn ForwardSpreadedTermStructure::max_date_checked(
  self : ForwardSpreadedTermStructure,
) -> @time.Date raise @base.QlError {
  max_date_checked(self)
}

///|
pub fn ForwardSpreadedTermStructure::day_counter_checked(
  self : ForwardSpreadedTermStructure,
) -> @time.DayCounter raise @base.QlError {
  DerivedYieldTermStructure::day_counter(self)
}

///|
pub fn ForwardSpreadedTermStructure::calendar_checked(
  self : ForwardSpreadedTermStructure,
) -> @time.Calendar raise @base.QlError {
  relative_calendar_checked(self)
}

///|
pub impl YieldTermStructure for ForwardSpreadedTermStructure with fn zero_yield_impl(
  self,
  time,
) raise {
  let original = self.derived_base_.original_curve().get()
  let zero_rate = YieldTermStructure::zero_rate(
    original,
    time,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
    extrapolate=true,
  )
  zero_rate.rate() + @quotes.Quote::value(self.spread_.get())
}

///|
pub impl @observe.Observable for ForwardSpreadedTermStructure with fn node(self) {
  self.derived_base_.yield_base_.term_structure().node
}

///|
pub impl @curvebase.TermStructure for ForwardSpreadedTermStructure with fn base(
  self,
) {
  self.derived_base_.term_structure()
}

///|
pub impl @curvebase.TermStructure for ForwardSpreadedTermStructure with fn max_date(
  self,
) {
  DerivedYieldTermStructure::max_date(self)
}

///|
pub impl @curvebase.TermStructure for ForwardSpreadedTermStructure with fn day_counter(
  self,
) {
  derived_term_structure_day_counter(self)
}

///|
pub impl @curvebase.TermStructure for ForwardSpreadedTermStructure with fn calendar(
  self,
) {
  relative_term_structure_calendar(self)
}

///|
pub impl @curvebase.TermStructure for ForwardSpreadedTermStructure with fn reference_date(
  self,
) raise {
  relative_term_structure_reference_date(self)
}

///|
pub impl @curvebase.TermStructure for ForwardSpreadedTermStructure with fn settlement_days(
  self,
) raise {
  relative_term_structure_settlement_days(self)
}

///|
pub impl @curvebase.TermStructure for ForwardSpreadedTermStructure with fn update(
  self,
) {
  YieldTermStructure::update(self)
}

///|
pub impl YieldTermStructure for ForwardSpreadedTermStructure with fn yield_base(
  self,
) {
  self.derived_base_.yield_base_
}

///|
pub impl YieldTermStructure for ForwardSpreadedTermStructure with fn update(
  self,
) {
  self.derived_base_.update_yield(self)
}

///|
pub impl DerivedYieldTermStructure for ForwardSpreadedTermStructure with fn derived_base(
  self,
) {
  self.derived_base_
}

///|
pub impl RelativeDerivedYieldTermStructure for ForwardSpreadedTermStructure

///|
pub impl ZeroYieldStructure for ForwardSpreadedTermStructure with fn zero_base(
  self,
) {
  self.zero_base_
}

///|
pub impl @curvebase.TermStructure for ForwardSpreadedTermStructure with fn publish_self(
  self,
) {
  publish_yield_term_structure(self)
}
