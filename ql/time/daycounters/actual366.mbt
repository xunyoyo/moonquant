// Ported from QuantLib v1.44 ql/time/daycounters/actual366.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2022 Ignacio Anguita

///|
pub struct Actual366 {
  priv counter : @time.DayCounter
}

///|
priv struct Actual366Impl {
  include_last_day : Bool
}

///|
pub fn Actual366::new(include_last_day~ : Bool = false) -> Actual366 {
  let implementation : &@time.DayCounterImpl = Actual366Impl::{
    include_last_day,
  }
  { counter: @time.DayCounter::new(implementation=Some(implementation)), }
}

///|
pub fn Actual366::name(self : Actual366) -> String raise @base.QlError {
  self.counter.name()
}

///|
pub fn Actual366::to_day_counter(self : Actual366) -> @time.DayCounter {
  self.counter
}

///|
pub fn Actual366::day_count(
  self : Actual366,
  first : @time.Date,
  second : @time.Date,
) -> Int32 raise @base.QlError {
  self.counter.day_count(first, second)
}

///|
pub fn Actual366::year_fraction(
  self : Actual366,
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
impl @time.DayCounterImpl for Actual366Impl with fn name(self) raise @base.QlError {
  if self.include_last_day {
    "Actual/366 (inc)"
  } else {
    "Actual/366"
  }
}

///|
impl @time.DayCounterImpl for Actual366Impl with fn day_count(
  self,
  first,
  second,
) raise @base.QlError {
  second.days_since(first) + (if self.include_last_day { 1 } else { 0 })
}

///|
impl @time.DayCounterImpl for Actual366Impl with fn year_fraction(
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
  366.0
}
