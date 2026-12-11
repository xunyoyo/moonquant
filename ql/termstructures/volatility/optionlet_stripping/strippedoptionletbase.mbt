// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/strippedoptionletbase.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2015 Peter Caspers

///|
/// Shared lazy-object state for a stripped optionlet volatility source.
pub struct StrippedOptionletBaseBase {
  lazy_base : @observe.LazyObjectBase
}

///|
/// Creates the shared lazy-object state.
pub fn StrippedOptionletBaseBase::new() -> StrippedOptionletBaseBase {
  { lazy_base: @observe.LazyObjectBase::new(), }
}

///|
/// Abstract interface for time-indexed optionlet volatilities.
pub(open) trait StrippedOptionletBase: @observe.LazyObjectBehavior {
  fn stripped_optionlet_base(Self) -> StrippedOptionletBaseBase
  fn base(Self) -> @observe.LazyObjectBase = _
  /// Returns a read-only view, following the C++ const-reference contract (K0033).
  fn optionlet_strikes(Self, @base.Size) -> ArrayView[Double]
  /// Returns a read-only view, following the C++ const-reference contract (K0033).
  fn optionlet_volatilities(Self, @base.Size) -> ArrayView[Double] raise @base.QlError
  /// Returns a read-only view, following the C++ const-reference contract (K0033).
  fn optionlet_fixing_dates(Self) -> ArrayView[@time.Date] raise @base.QlError
  /// Returns a read-only view, following the C++ const-reference contract (K0033).
  fn optionlet_fixing_times(Self) -> ArrayView[Double] raise @base.QlError
  fn optionlet_maturities(Self) -> @base.Size
  /// Returns a read-only view, following the C++ const-reference contract (K0033).
  fn atm_optionlet_rates(Self) -> ArrayView[Double] raise @base.QlError
  fn day_counter(Self) -> @time.DayCounter
  fn calendar(Self) -> @time.Calendar
  fn settlement_days(Self) -> @base.Natural
  fn business_day_convention(Self) -> @time.BusinessDayConvention
  fn volatility_type(Self) -> @volatility.VolatilityType
  fn displacement(Self) -> Double
}

///|
/// Exposes the inherited LazyObject state to implementations.
impl StrippedOptionletBase with fn base(self) {
  self.stripped_optionlet_base().lazy_base
}
