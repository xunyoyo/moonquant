// Ported from QuantLib v1.44 ql/time/daycounters/actual36525.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2022 Ignacio Anguita

///|
pub struct Actual36525 {
  priv counter : @time.DayCounter
}

///|
priv struct Actual36525Impl {
  include_last_day : Bool
}

///|
pub fn Actual36525::new(include_last_day~ : Bool = false) -> Actual36525 {
  let implementation : &@time.DayCounterImpl = Actual36525Impl::{
    include_last_day,
  }
  { counter: @time.DayCounter::new(implementation=Some(implementation)), }
}

///|
pub fn Actual36525::name(self : Actual36525) -> String raise @base.QlError {
  self.counter.name()
}

///|
pub fn Actual36525::to_day_counter(self : Actual36525) -> @time.DayCounter {
  self.counter
}

///|
pub fn Actual36525::day_count(
  self : Actual36525,
  first : @time.Date,
  second : @time.Date,
) -> Int32 raise @base.QlError {
  self.counter.day_count(first, second)
}

///|
pub fn Actual36525::year_fraction(
  self : Actual36525,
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
impl @time.DayCounterImpl for Actual36525Impl with fn name(self) raise @base.QlError {
  if self.include_last_day {
    "Actual/365.25 (inc)"
  } else {
    "Actual/365.25"
  }
}

///|
impl @time.DayCounterImpl for Actual36525Impl with fn day_count(
  self,
  first,
  second,
) raise @base.QlError {
  second.days_since(first) + (if self.include_last_day { 1 } else { 0 })
}

///|
impl @time.DayCounterImpl for Actual36525Impl with fn year_fraction(
  self,
  first,
  second,
  _,
  _,
) raise @base.QlError {
  (
    @time.days_between(first, second) +
    (if self.include_last_day { 1.0 } else { 0.0 })
  ) /
  365.25
}
