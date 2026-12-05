// Ported from QuantLib v1.44 ql/time/daycounter.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl
// Copyright (C) 2004 Jeff Yu

///|
/// Bridge implementation for a day-count convention.
pub(open) trait DayCounterImpl {
  fn name(Self) -> String raise @base.QlError
  fn day_count(Self, Date, Date) -> Int32 raise @base.QlError = _
  fn year_fraction(Self, Date, Date, Date, Date) -> @base.Time raise @base.QlError
}

///|
/// Day counter backed by a convention-specific implementation.
pub struct DayCounter {
  priv implementation : &DayCounterImpl?
}

///|
/// Creates an empty placeholder or a day counter backed by an implementation.
pub fn DayCounter::new(implementation~ : &DayCounterImpl? = None) -> DayCounter {
  { implementation, }
}

///|
pub fn DayCounter::empty(self : DayCounter) -> Bool {
  self.implementation is None
}

///|
pub fn DayCounter::name(self : DayCounter) -> String raise @base.QlError {
  match self.implementation {
    Some(implementation) => DayCounterImpl::name(implementation)
    None => @base.ql_fail("no day counter implementation provided")
  }
}

///|
impl DayCounterImpl with fn day_count(_, first, second) raise @base.QlError {
  second.days_since(first)
}

///|
/// Compares day counters by implementation name, matching QuantLib's operator==.
pub fn DayCounter::equal(
  self : DayCounter,
  other : DayCounter,
) -> Bool raise @base.QlError {
  match (self.implementation, other.implementation) {
    (None, None) => true
    (Some(left), Some(right)) =>
      DayCounterImpl::name(left) == DayCounterImpl::name(right)
    _ => false
  }
}

///|
/// Returns whether the day counters have different implementation names.
pub fn DayCounter::not_equal(
  self : DayCounter,
  other : DayCounter,
) -> Bool raise @base.QlError {
  !self.equal(other)
}

///|
pub fn DayCounter::day_count(
  self : DayCounter,
  first : Date,
  second : Date,
) -> Int32 raise @base.QlError {
  match self.implementation {
    Some(implementation) =>
      DayCounterImpl::day_count(implementation, first, second)
    None => @base.ql_fail("no day counter implementation provided")
  }
}

///|
pub fn DayCounter::year_fraction(
  self : DayCounter,
  first : Date,
  second : Date,
  reference_period_start~ : Date = Default::default(),
  reference_period_end~ : Date = Default::default(),
) -> @base.Time raise @base.QlError {
  match self.implementation {
    Some(implementation) =>
      DayCounterImpl::year_fraction(
        implementation, first, second, reference_period_start, reference_period_end,
      )
    None => @base.ql_fail("no day counter implementation provided")
  }
}
