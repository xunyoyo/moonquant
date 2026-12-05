// Ported from QuantLib v1.44 ql/time/daycounters/actual360.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
pub struct Actual360 {
  priv counter : @time.DayCounter
}

///|
priv struct Actual360Impl {
  include_last_day : Bool
}

///|
pub fn Actual360::new(include_last_day~ : Bool = false) -> Actual360 {
  let implementation : &@time.DayCounterImpl = Actual360Impl::{
    include_last_day,
  }
  { counter: @time.DayCounter::new(implementation=Some(implementation)), }
}

///|
pub fn Actual360::name(self : Actual360) -> String raise @base.QlError {
  self.counter.name()
}

///|
pub fn Actual360::to_day_counter(self : Actual360) -> @time.DayCounter {
  self.counter
}

///|
pub fn Actual360::day_count(
  self : Actual360,
  first : @time.Date,
  second : @time.Date,
) -> Int32 raise @base.QlError {
  self.counter.day_count(first, second)
}

///|
pub fn Actual360::year_fraction(
  self : Actual360,
  first : @time.Date,
  second : @time.Date,
  reference_period_start~ : @time.Date = Default::default(),
  reference_period_end~ : @time.Date = Default::default(),
) -> Double raise @base.QlError {
  self.counter.year_fraction(
    first,
    second,
    reference_period_start~,
    reference_period_end~,
  )
}

///|
impl @time.DayCounterImpl for Actual360Impl with fn name(self) raise @base.QlError {
  if self.include_last_day {
    "Actual/360 (inc)"
  } else {
    "Actual/360"
  }
}

///|
impl @time.DayCounterImpl for Actual360Impl with fn day_count(
  self,
  first,
  second,
) raise @base.QlError {
  second.days_since(first) + (if self.include_last_day { 1 } else { 0 })
}

///|
impl @time.DayCounterImpl for Actual360Impl with fn year_fraction(
  self,
  first,
  second,
  _,
  _,
) raise @base.QlError {
  (
    second.days_since(first).to_double() +
    (if self.include_last_day { 1.0 } else { 0.0 })
  ) /
  360.0
}
