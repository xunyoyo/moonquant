// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/impliedvoltermstructure.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano

///|
/// Black variance term structure implied at a later reference date.
pub struct ImpliedVolTermStructure {
  priv base_ : BlackVolTermStructureBase
  priv original_ : @observe.Handle[&BlackVolTermStructure]
}

///|
pub fn ImpliedVolTermStructure::new(
  original : @observe.Handle[&BlackVolTermStructure],
  reference_date : @time.Date,
) -> ImpliedVolTermStructure raise @base.QlError {
  let base = BlackVolTermStructureBase::with_reference_date(reference_date)
  base.volatility_base().term_structure().node.register_with(
    @observe.Observable::node(original),
  )
  { base_: base, original_: original, }
}

///|
pub impl BlackVolTermStructure for ImpliedVolTermStructure with fn black_vol_base(
  self,
) {
  self.base_
}

///|
pub impl BlackVarianceTermStructure for ImpliedVolTermStructure

///|
pub impl @observe.Observable for ImpliedVolTermStructure with fn node(self) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for ImpliedVolTermStructure with fn base(self) {
  self.base_.volatility_base().term_structure()
}

///|
/// MoonBit defines a fallback for an empty handle, a case outside QuantLib's
/// defined behavior. TermStructureBase has no maturity bound.
pub impl @curvebase.TermStructure for ImpliedVolTermStructure with fn max_date(
  self,
) {
  self.max_date_checked() catch {
    _ => @time.Date::max_date()
  }
}

///|
/// Falls back to the base day counter when the original handle is empty.
pub impl @curvebase.TermStructure for ImpliedVolTermStructure with fn day_counter(
  self,
) {
  self.day_counter_checked() catch {
    _ => self.base_.volatility_base().term_structure().day_counter()
  }
}

///|
pub impl @volatility.VolatilityTermStructure for ImpliedVolTermStructure with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
/// Falls back to the lowest supported strike when the original handle is empty.
pub impl @volatility.VolatilityTermStructure for ImpliedVolTermStructure with fn min_strike(
  self,
) {
  self.min_strike_checked() catch {
    _ => @base.QL_MIN_REAL
  }
}

///|
/// Falls back to the highest supported strike when the original handle is empty.
pub impl @volatility.VolatilityTermStructure for ImpliedVolTermStructure with fn max_strike(
  self,
) {
  self.max_strike_checked() catch {
    _ => @base.QL_MAX_REAL
  }
}

///|
fn ImpliedVolTermStructure::original_structure(
  self : ImpliedVolTermStructure,
) -> &BlackVolTermStructure raise @base.QlError {
  self.original_.get() catch {
    _ => @base.ql_fail("original volatility term structure handle is empty")
  }
}

///|
/// Returns the original curve's maximum date or raises if its handle is empty.
pub fn ImpliedVolTermStructure::max_date_checked(
  self : ImpliedVolTermStructure,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::max_date(self.original_structure())
}

///|
/// Returns the original curve's day counter or raises if its handle is empty.
pub fn ImpliedVolTermStructure::day_counter_checked(
  self : ImpliedVolTermStructure,
) -> @time.DayCounter raise @base.QlError {
  @curvebase.TermStructure::day_counter(self.original_structure())
}

///|
/// Returns the original curve's minimum strike or raises if its handle is empty.
pub fn ImpliedVolTermStructure::min_strike_checked(
  self : ImpliedVolTermStructure,
) -> Double raise @base.QlError {
  @volatility.VolatilityTermStructure::min_strike(self.original_structure())
}

///|
/// Returns the original curve's maximum strike or raises if its handle is empty.
pub fn ImpliedVolTermStructure::max_strike_checked(
  self : ImpliedVolTermStructure,
) -> Double raise @base.QlError {
  @volatility.VolatilityTermStructure::max_strike(self.original_structure())
}

///|
pub impl BlackVolTermStructure for ImpliedVolTermStructure with fn black_variance_impl(
  self,
  time,
  strike,
) raise @base.QlError {
  let original = self.original_.get()
  let time_shift = self
    .day_counter()
    .year_fraction(
      @curvebase.TermStructure::reference_date(original),
      @curvebase.TermStructure::reference_date(self),
    )
  BlackVolTermStructure::black_forward_variance_time(
    original,
    time_shift,
    time_shift + time,
    strike,
    extrapolate=true,
  )
}

///|
pub fn ImpliedVolTermStructure::day_counter(
  self : ImpliedVolTermStructure,
) -> @time.DayCounter {
  @curvebase.TermStructure::day_counter(self)
}

///|
/// K0001 uses a typed visitor callback for C++ acyclic visitor dispatch.
pub fn ImpliedVolTermStructure::accept(
  self : ImpliedVolTermStructure,
  visitor : @observe.Visitor[ImpliedVolTermStructure],
) -> Unit raise {
  (visitor.visit)(self)
}
