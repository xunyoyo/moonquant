// Ported from QuantLib v1.44 ql/time/daycounters/actual365fixed.hpp.
// Ported from QuantLib v1.44 ql/time/daycounters/actual365fixed.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2004 Ferdinando Ametrano
// Copyright (C) 2013 BGC Partners L.P.

///|
pub(all) enum Actual365FixedConvention {
  Standard
  Canadian
  NoLeap
}

///|
pub struct Actual365Fixed {
  priv counter : @time.DayCounter
}

///|
pub fn Actual365Fixed::new(
  convention~ : Actual365FixedConvention = Standard,
) -> Actual365Fixed {
  let implementation : &@time.DayCounterImpl? = Some(
    match convention {
      Standard => {
        let implementation : &@time.DayCounterImpl = Actual365FixedStandardImpl::{
        }
        implementation
      }
      Canadian => {
        let implementation : &@time.DayCounterImpl = Actual365FixedCanadianImpl::{
        }
        implementation
      }
      NoLeap => {
        let implementation : &@time.DayCounterImpl = Actual365FixedNoLeapImpl::{
        }
        implementation
      }
    },
  )
  { counter: @time.DayCounter::new(implementation~), }
}

///|
pub fn Actual365Fixed::name(
  self : Actual365Fixed,
) -> String raise @base.QlError {
  self.counter.name()
}

///|
pub fn Actual365Fixed::to_day_counter(
  self : Actual365Fixed,
) -> @time.DayCounter {
  self.counter
}

///|
pub fn Actual365Fixed::day_count(
  self : Actual365Fixed,
  first : @time.Date,
  second : @time.Date,
) -> Int32 raise @base.QlError {
  self.counter.day_count(first, second)
}

///|
pub fn Actual365Fixed::year_fraction(
  self : Actual365Fixed,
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
priv struct Actual365FixedStandardImpl {}

///|
impl @time.DayCounterImpl for Actual365FixedStandardImpl with fn name(_) raise @base.QlError {
  "Actual/365 (Fixed)"
}

///|
impl @time.DayCounterImpl for Actual365FixedStandardImpl with fn year_fraction(
  _,
  first,
  second,
  _,
  _,
) raise @base.QlError {
  second.days_since(first).to_double() / 365.0
}

///|
priv struct Actual365FixedCanadianImpl {}

///|
impl @time.DayCounterImpl for Actual365FixedCanadianImpl with fn name(_) raise @base.QlError {
  "Actual/365 (Fixed) Canadian Bond"
}

///|
impl @time.DayCounterImpl for Actual365FixedCanadianImpl with fn year_fraction(
  _,
  first,
  second,
  reference_start,
  reference_end,
) raise @base.QlError {
  if first == second {
    return 0.0
  }
  @base.ql_require(
    reference_start != Default::default(),
    "invalid refPeriodStart",
  )
  @base.ql_require(reference_end != Default::default(), "invalid refPeriodEnd")

  let day_count = second.days_since(first)
  let reference_days = reference_end.days_since(reference_start)
  let raw_months = 12.0 * reference_days.to_double() / 365.0
  let months = if raw_months >= 0.0 {
    (raw_months + 0.5).to_int()
  } else {
    (raw_months - 0.5).to_int()
  }
  @base.ql_require(
    months != 0,
    "invalid reference period for Act/365 Canadian; must be longer than a month",
  )
  let frequency = 12 / months
  @base.ql_require(
    frequency != 0,
    "invalid reference period for Act/365 Canadian; must not be longer than a year",
  )

  if day_count < 365 / frequency {
    day_count.to_double() / 365.0
  } else {
    1.0 / frequency.to_double() -
    (reference_days - day_count).to_double() / 365.0
  }
}

///|
priv struct Actual365FixedNoLeapImpl {}

///|
impl @time.DayCounterImpl for Actual365FixedNoLeapImpl with fn name(_) raise @base.QlError {
  "Actual/365 (No Leap)"
}

///|
fn actual365_no_leap_day_count(
  first : @time.Date,
  second : @time.Date,
) -> Int32 {
  let month_offsets : ReadOnlyArray[Int32] = [
    0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334,
  ]
  let (first_year, first_month, first_day) = first.year_month_day()
  let (second_year, second_month, second_day) = second.year_month_day()
  let first_serial = first_day +
    month_offsets[first_month - 1] +
    first_year * 365
  let second_serial = second_day +
    month_offsets[second_month - 1] +
    second_year * 365
  let first_serial = if first_month == 2 && first_day == 29 {
    first_serial - 1
  } else {
    first_serial
  }
  let second_serial = if second_month == 2 && second_day == 29 {
    second_serial - 1
  } else {
    second_serial
  }
  second_serial - first_serial
}

///|
impl @time.DayCounterImpl for Actual365FixedNoLeapImpl with fn day_count(
  _,
  first,
  second,
) raise @base.QlError {
  actual365_no_leap_day_count(first, second)
}

///|
impl @time.DayCounterImpl for Actual365FixedNoLeapImpl with fn year_fraction(
  _,
  first,
  second,
  _,
  _,
) raise @base.QlError {
  actual365_no_leap_day_count(first, second).to_double() / 365.0
}
