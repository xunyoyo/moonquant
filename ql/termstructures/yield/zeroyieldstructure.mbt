// Ported from QuantLib v1.44 ql/termstructures/yield/zeroyieldstructure.hpp.
// Ported from QuantLib v1.44 ql/termstructures/yield/zeroyieldstructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004 StatPro Italia srl
// Copyright (C) 2009 Ferdinando Ametrano

///|
/// State and constructors for the C++ protected ZeroYieldStructure base.
pub struct ZeroYieldStructureBase {
  priv yield_base_ : YieldTermStructureBase
}

///|
/// Creates a zero-yield structure with an unset reference date.
pub fn ZeroYieldStructureBase::new(
  day_counter? : @time.DayCounter,
) -> ZeroYieldStructureBase {
  { yield_base_: YieldTermStructureBase::new(day_counter?), }
}

///|
/// Creates a zero-yield structure with a fixed reference date.
pub fn ZeroYieldStructureBase::with_reference_date(
  reference_date : @time.Date,
  calendar? : @time.Calendar,
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> ZeroYieldStructureBase raise @base.QlError {
  {
    yield_base_: YieldTermStructureBase::with_reference_date(
      reference_date,
      calendar?,
      day_counter?,
      jumps?,
      jump_dates?,
    ),
  }
}

///|
/// Creates a zero-yield structure with a moving reference date.
pub fn ZeroYieldStructureBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> ZeroYieldStructureBase raise @base.QlError {
  {
    yield_base_: YieldTermStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      day_counter?,
      jumps?,
      jump_dates?,
    ),
  }
}

///|
/// Returns the shared yield-structure state for derived classes.
pub fn ZeroYieldStructureBase::yield_base(
  self : ZeroYieldStructureBase,
) -> YieldTermStructureBase {
  self.yield_base_
}

///|
/// Adapter marker for annual continuously compounded zero-yield curves. The
/// callback is inherited from YieldTermStructure so its default discount
/// implementation remains available through the parent trait.
pub(open) trait ZeroYieldStructure: YieldTermStructure {
  fn zero_base(Self) -> ZeroYieldStructureBase
}
