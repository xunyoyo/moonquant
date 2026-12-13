// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/andreasenhugelocalvoladapter.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/andreasenhugelocalvoladapter.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017, 2018 Klaus Spanderen

///|
/// Exposes Andreasen-Huge interpolation as a local volatility term structure.
pub struct AndreasenHugeLocalVolAdapter {
  priv base_ : @volatility.VolatilityTermStructureBase
  priv interpolation : AndreasenHugeVolatilityInterpl
  priv calendar_fallback : @time.Calendar
  priv day_counter_fallback : @time.DayCounter
}

///|
pub fn AndreasenHugeLocalVolAdapter::new(
  interpolation : AndreasenHugeVolatilityInterpl,
) -> Self {
  let (calendar_fallback, day_counter_fallback) = try {
    let curve = interpolation.risk_free_rate().get()
    (
      @curvebase.TermStructure::calendar(curve),
      @curvebase.TermStructure::day_counter(curve),
    )
  } catch {
    _ => (@time.Calendar::new(), @time.DayCounter::new())
  }
  {
    base_: @volatility.VolatilityTermStructureBase::new(Following),
    interpolation,
    calendar_fallback,
    day_counter_fallback,
  }
}

///|
pub fn AndreasenHugeLocalVolAdapter::max_date(self : Self) -> @time.Date {
  self.interpolation.max_date()
}

///|
pub fn AndreasenHugeLocalVolAdapter::min_strike(_self : Self) -> Double {
  0.0
}

///|
pub fn AndreasenHugeLocalVolAdapter::max_strike(_self : Self) -> Double {
  @base.QL_MAX_REAL
}

///|
/// Returns the calendar of the currently linked risk-free curve.
pub fn AndreasenHugeLocalVolAdapter::calendar_checked(
  self : Self,
) -> @time.Calendar raise @base.QlError {
  @curvebase.TermStructure::calendar(self.interpolation.risk_free_rate().get())
}

///|
/// Returns the day counter of the currently linked risk-free curve.
pub fn AndreasenHugeLocalVolAdapter::day_counter_checked(
  self : Self,
) -> @time.DayCounter raise @base.QlError {
  @curvebase.TermStructure::day_counter(
    self.interpolation.risk_free_rate().get(),
  )
}

///|
/// The non-raising term-structure accessor uses the construction-time fallback (K0054).
pub fn AndreasenHugeLocalVolAdapter::calendar(self : Self) -> @time.Calendar {
  self.calendar_checked() catch {
    _ => self.calendar_fallback
  }
}

///|
/// The non-raising term-structure accessor uses the construction-time fallback (K0054).
pub fn AndreasenHugeLocalVolAdapter::day_counter(
  self : Self,
) -> @time.DayCounter {
  self.day_counter_checked() catch {
    _ => self.day_counter_fallback
  }
}

///|
pub fn AndreasenHugeLocalVolAdapter::reference_date(
  self : Self,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::reference_date(
    self.interpolation.risk_free_rate().get(),
  )
}

///|
pub fn AndreasenHugeLocalVolAdapter::settlement_days(
  self : Self,
) -> Int32 raise @base.QlError {
  @curvebase.TermStructure::settlement_days(
    self.interpolation.risk_free_rate().get(),
  )
}

///|
pub impl @volatility.VolatilityTermStructure for AndreasenHugeLocalVolAdapter with fn volatility_base(
  self,
) {
  self.base_
}

///|
pub impl @volatility.VolatilityTermStructure for AndreasenHugeLocalVolAdapter with fn min_strike(
  self,
) {
  self.min_strike()
}

///|
pub impl @volatility.VolatilityTermStructure for AndreasenHugeLocalVolAdapter with fn max_strike(
  self,
) {
  self.max_strike()
}

///|
pub impl @curvebase.TermStructure for AndreasenHugeLocalVolAdapter with fn base(
  self,
) {
  self.base_.term_structure()
}

///|
pub impl @curvebase.TermStructure for AndreasenHugeLocalVolAdapter with fn max_date(
  self,
) {
  self.max_date()
}

///|
pub impl @curvebase.TermStructure for AndreasenHugeLocalVolAdapter with fn calendar(
  self,
) {
  self.calendar()
}

///|
pub impl @curvebase.TermStructure for AndreasenHugeLocalVolAdapter with fn day_counter(
  self,
) {
  self.day_counter()
}

///|
pub impl @curvebase.TermStructure for AndreasenHugeLocalVolAdapter with fn reference_date(
  self,
) {
  self.reference_date()
}

///|
pub impl @curvebase.TermStructure for AndreasenHugeLocalVolAdapter with fn settlement_days(
  self,
) {
  self.settlement_days()
}

///|
pub impl @observe.Observable for AndreasenHugeLocalVolAdapter with fn node(self) {
  self.base_.term_structure().node
}

///|
pub impl @equityfx.LocalVolTermStructure for AndreasenHugeLocalVolAdapter with fn local_vol_impl(
  self,
  time,
  strike,
) raise @base.QlError {
  let lower = self.interpolation.min_strike()
  let upper = self.interpolation.max_strike()
  let above_lower = if lower < strike { strike } else { lower }
  let clamped = if above_lower < upper { above_lower } else { upper }
  @base.ql_wrap(() => self.interpolation.local_vol(time, clamped))
}
