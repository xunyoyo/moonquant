// Ported from QuantLib v1.44 ql/time/daycounters/one.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano

///|
pub struct OneDayCounter {
  priv counter : @time.DayCounter
}

///|
priv struct OneDayCounterImpl {}

///|
pub fn OneDayCounter::new() -> OneDayCounter {
  let implementation : &@time.DayCounterImpl = OneDayCounterImpl::{ }
  { counter: @time.DayCounter::new(implementation=Some(implementation)), }
}

///|
pub fn OneDayCounter::name(self : OneDayCounter) -> String raise @base.QlError {
  self.counter.name()
}

///|
pub fn OneDayCounter::to_day_counter(self : OneDayCounter) -> @time.DayCounter {
  self.counter
}

///|
pub fn OneDayCounter::day_count(
  self : OneDayCounter,
  first : @time.Date,
  second : @time.Date,
) -> Int32 raise @base.QlError {
  self.counter.day_count(first, second)
}

///|
pub fn OneDayCounter::year_fraction(
  self : OneDayCounter,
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
impl @time.DayCounterImpl for OneDayCounterImpl with fn name(_) raise @base.QlError {
  "1/1"
}

///|
impl @time.DayCounterImpl for OneDayCounterImpl with fn day_count(
  _,
  first,
  second,
) raise @base.QlError {
  if second >= first {
    1
  } else {
    -1
  }
}

///|
impl @time.DayCounterImpl for OneDayCounterImpl with fn year_fraction(
  self,
  first,
  second,
  _,
  _,
) raise @base.QlError {
  @time.DayCounterImpl::day_count(self, first, second).to_double()
}
