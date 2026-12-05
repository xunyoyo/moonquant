// Ported from QuantLib v1.44 ql/time/daycounters/simpledaycounter.hpp.
// Ported from QuantLib v1.44 ql/time/daycounters/simpledaycounter.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl

///|
pub struct SimpleDayCounter {
  priv counter : @time.DayCounter
}

///|
priv struct SimpleDayCounterImpl {
  fallback : @time.DayCounter
}

///|
pub fn SimpleDayCounter::new() -> SimpleDayCounter {
  let fallback = Thirty360::new(BondBasis).to_day_counter()
  let implementation : &@time.DayCounterImpl = SimpleDayCounterImpl::{
    fallback,
  }
  { counter: @time.DayCounter::new(implementation=Some(implementation)), }
}

///|
pub fn SimpleDayCounter::name(
  self : SimpleDayCounter,
) -> String raise @base.QlError {
  self.counter.name()
}

///|
pub fn SimpleDayCounter::to_day_counter(
  self : SimpleDayCounter,
) -> @time.DayCounter {
  self.counter
}

///|
pub fn SimpleDayCounter::day_count(
  self : SimpleDayCounter,
  first : @time.Date,
  second : @time.Date,
) -> Int32 raise @base.QlError {
  self.counter.day_count(first, second)
}

///|
pub fn SimpleDayCounter::year_fraction(
  self : SimpleDayCounter,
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
impl @time.DayCounterImpl for SimpleDayCounterImpl with fn name(_) raise @base.QlError {
  "Simple"
}

///|
impl @time.DayCounterImpl for SimpleDayCounterImpl with fn day_count(
  self,
  first,
  second,
) raise @base.QlError {
  self.fallback.day_count(first, second)
}

///|
impl @time.DayCounterImpl for SimpleDayCounterImpl with fn year_fraction(
  self,
  first,
  second,
  _,
  _,
) raise @base.QlError {
  let day1 = first.day()
  let day2 = second.day()
  if day1 == day2 ||
    (day1 > day2 && second.is_end_of_month()) ||
    (day1 < day2 && first.is_end_of_month()) {
    (second.year() - first.year()).to_double() +
    (second.month() - first.month()).to_double() / 12.0
  } else {
    self.fallback.year_fraction(first, second)
  }
}
