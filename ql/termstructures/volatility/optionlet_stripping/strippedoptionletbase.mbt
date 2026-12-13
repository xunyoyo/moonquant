// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/strippedoptionletbase.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/strippedoptionletadapter.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2007 Katiuscia Manzoni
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
  /// K0053: derived strippers return Some(self) for the dynamic_pointer_cast
  /// in strippedoptionletadapter.hpp, line 93.
  fn as_optionlet_stripper(Self) -> &OptionletStripper? = _
  fn stripped_optionlet_base(Self) -> StrippedOptionletBaseBase
  fn base(Self) -> @observe.LazyObjectBase = _
  /// Returns a read-only view, following the C++ const-reference contract (K0033).
  fn optionlet_strikes(Self, @base.Size) -> ArrayView[Double] = _
  /// Implements the virtual optionletStrikes accessor (D0377).
  fn checked_optionlet_strikes(Self, @base.Size) -> ArrayView[Double] raise @base.QlError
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
  fn settlement_days(Self) -> @base.Natural = _
  /// Implements the virtual settlementDays accessor (D0377).
  fn checked_settlement_days(Self) -> @base.Natural raise @base.QlError
  fn business_day_convention(Self) -> @time.BusinessDayConvention
  fn volatility_type(Self) -> @volatility.VolatilityType
  fn displacement(Self) -> Double
}

///|
/// Exposes the inherited LazyObject state to implementations.
impl StrippedOptionletBase with fn base(self) {
  self.stripped_optionlet_base().lazy_base
}

///|
impl StrippedOptionletBase with fn as_optionlet_stripper(_self) {
  None
}

///|
impl StrippedOptionletBase with fn optionlet_strikes(self, index) {
  // K0059: the compatibility accessor cannot raise (optionletstripper.cpp:110-114).
  self.checked_optionlet_strikes(index) catch {
    error => abort(error.message())
  }
}

///|
impl StrippedOptionletBase with fn settlement_days(self) {
  // K0059: the compatibility accessor cannot raise (optionletstripper.cpp:170-172).
  self.checked_settlement_days() catch {
    error => abort(error.message())
  }
}
