// Ported from QuantLib v1.44 ql/time/daycounters/thirty365.hpp.
// Ported from QuantLib v1.44 ql/time/daycounters/thirty365.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 StatPro Italia srl

///|
pub struct Thirty365 {
  priv counter : @time.DayCounter
}

///|
priv struct Thirty365Impl {}

///|
pub fn Thirty365::new() -> Thirty365 {
  let implementation : &@time.DayCounterImpl = Thirty365Impl::{ }
  { counter: @time.DayCounter::new(implementation=Some(implementation)), }
}

///|
pub fn Thirty365::name(self : Thirty365) -> String raise @base.QlError {
  self.counter.name()
}

///|
pub fn Thirty365::to_day_counter(self : Thirty365) -> @time.DayCounter {
  self.counter
}

///|
pub fn Thirty365::day_count(
  self : Thirty365,
  first : @time.Date,
  second : @time.Date,
) -> Int32 raise @base.QlError {
  self.counter.day_count(first, second)
}

///|
pub fn Thirty365::year_fraction(
  self : Thirty365,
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
impl @time.DayCounterImpl for Thirty365Impl with fn name(_) raise @base.QlError {
  "30/365"
}

///|
impl @time.DayCounterImpl for Thirty365Impl with fn day_count(_, first, second) raise @base.QlError {
  let (year1, month1, original_day1) = first.year_month_day()
  let (year2, month2, original_day2) = second.year_month_day()
  let day1 = if original_day1 == 31 { 30 } else { original_day1 }
  let day2 = if original_day2 == 31 { 30 } else { original_day2 }
  360 * (year2 - year1) + 30 * (month2 - month1) + day2 - day1
}

///|
impl @time.DayCounterImpl for Thirty365Impl with fn year_fraction(
  self,
  first,
  second,
  _,
  _,
) raise @base.QlError {
  @time.DayCounterImpl::day_count(self, first, second).to_double() / 365.0
}
