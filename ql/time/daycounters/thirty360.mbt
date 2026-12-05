// Ported from QuantLib v1.44 ql/time/daycounters/thirty360.hpp.
// Ported from QuantLib v1.44 ql/time/daycounters/thirty360.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2018 Alexey Indiryakov

///|
pub(all) enum Thirty360Convention {
  USA
  BondBasis
  European
  EurobondBasis
  Italian
  German
  ISMA
  ISDA
  NASD
}

///|
pub struct Thirty360 {
  priv counter : @time.DayCounter
}

///|
priv struct Thirty360Impl {
  convention : Thirty360Convention
  termination_date : @time.Date
}

///|
pub fn Thirty360::new(
  convention : Thirty360Convention,
  termination_date~ : @time.Date = Default::default(),
) -> Thirty360 {
  let implementation : &@time.DayCounterImpl = Thirty360Impl::{
    convention,
    termination_date,
  }
  { counter: @time.DayCounter::new(implementation=Some(implementation)), }
}

///|
pub fn Thirty360::name(self : Thirty360) -> String raise @base.QlError {
  self.counter.name()
}

///|
pub fn Thirty360::to_day_counter(self : Thirty360) -> @time.DayCounter {
  self.counter
}

///|
pub fn Thirty360::day_count(
  self : Thirty360,
  first : @time.Date,
  second : @time.Date,
) -> Int32 raise @base.QlError {
  self.counter.day_count(first, second)
}

///|
pub fn Thirty360::year_fraction(
  self : Thirty360,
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
impl @time.DayCounterImpl for Thirty360Impl with fn name(self) raise @base.QlError {
  match self.convention {
    USA => "30/360 (US)"
    BondBasis | ISMA => "30/360 (Bond Basis)"
    European | EurobondBasis => "30E/360 (Eurobond Basis)"
    Italian => "30/360 (Italian)"
    German | ISDA => "30E/360 (ISDA)"
    NASD => "30/360 (NASD)"
  }
}

///|
fn is_last_of_february(
  day : Int32,
  month : Int32,
  year : Int32,
) -> Bool raise @base.QlError {
  month == 2 && day == 28 + (if @time.Date::is_leap(year) { 1 } else { 0 })
}

///|
fn Thirty360Impl::thirty360_day_count(
  self : Thirty360Impl,
  first : @time.Date,
  second : @time.Date,
) -> Int32 raise @base.QlError {
  let (year1, month1, day1) = first.year_month_day()
  let (year2, month2, day2) = second.year_month_day()
  let (day1, day2, month2) = match self.convention {
    USA => {
      let february_start = is_last_of_february(day1, month1, year1)
      let day2 = if february_start && is_last_of_february(day2, month2, year2) {
        30
      } else {
        day2
      }
      let day1 = if february_start { 30 } else { day1 }
      let day2 = if day2 == 31 && day1 >= 30 { 30 } else { day2 }
      let day1 = if day1 == 31 { 30 } else { day1 }
      (day1, day2, month2)
    }
    BondBasis | ISMA => {
      let day1 = if day1 == 31 { 30 } else { day1 }
      let day2 = if day2 == 31 && day1 == 30 { 30 } else { day2 }
      (day1, day2, month2)
    }
    European | EurobondBasis =>
      (
        if day1 == 31 {
          30
        } else {
          day1
        },
        if day2 == 31 {
          30
        } else {
          day2
        },
        month2,
      )
    Italian => {
      let day1 = if day1 == 31 { 30 } else { day1 }
      let day2 = if day2 == 31 { 30 } else { day2 }
      let day1 = if month1 == 2 && day1 > 27 { 30 } else { day1 }
      let day2 = if month2 == 2 && day2 > 27 { 30 } else { day2 }
      (day1, day2, month2)
    }
    German | ISDA => {
      let day1 = if day1 == 31 { 30 } else { day1 }
      let day2 = if day2 == 31 { 30 } else { day2 }
      let day1 = if is_last_of_february(day1, month1, year1) {
        30
      } else {
        day1
      }
      let day2 = if second != self.termination_date &&
        is_last_of_february(day2, month2, year2) {
        30
      } else {
        day2
      }
      (day1, day2, month2)
    }
    NASD => {
      let day1 = if day1 == 31 { 30 } else { day1 }
      let day2 = if day2 == 31 && day1 >= 30 { 30 } else { day2 }
      if day2 == 31 && day1 < 30 {
        (day1, 1, month2 + 1)
      } else {
        (day1, day2, month2)
      }
    }
  }
  360 * (year2 - year1) + 30 * (month2 - month1) + day2 - day1
}

///|
impl @time.DayCounterImpl for Thirty360Impl with fn day_count(
  self,
  first,
  second,
) raise @base.QlError {
  self.thirty360_day_count(first, second)
}

///|
impl @time.DayCounterImpl for Thirty360Impl with fn year_fraction(
  self,
  first,
  second,
  _,
  _,
) raise @base.QlError {
  self.thirty360_day_count(first, second).to_double() / 360.0
}
