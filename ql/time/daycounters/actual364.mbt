// Ported from QuantLib v1.44 ql/time/daycounters/actual364.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 StatPro Italia srl

///|
pub struct Actual364 {
  priv counter : @time.DayCounter
}

///|
priv struct Actual364Impl {}

///|
pub fn Actual364::new() -> Actual364 {
  let implementation : &@time.DayCounterImpl = Actual364Impl::{ }
  { counter: @time.DayCounter::new(implementation=Some(implementation)), }
}

///|
pub fn Actual364::name(self : Actual364) -> String raise @base.QlError {
  self.counter.name()
}

///|
pub fn Actual364::to_day_counter(self : Actual364) -> @time.DayCounter {
  self.counter
}

///|
pub fn Actual364::day_count(
  self : Actual364,
  first : @time.Date,
  second : @time.Date,
) -> Int32 raise @base.QlError {
  self.counter.day_count(first, second)
}

///|
pub fn Actual364::year_fraction(
  self : Actual364,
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
impl @time.DayCounterImpl for Actual364Impl with fn name(_) raise @base.QlError {
  "Actual/364"
}

///|
impl @time.DayCounterImpl for Actual364Impl with fn year_fraction(
  _,
  first,
  second,
  _,
  _,
) raise @base.QlError {
  @time.days_between(first, second) / 364.0
}
