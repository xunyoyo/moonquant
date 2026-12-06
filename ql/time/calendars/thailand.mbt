// Ported from QuantLib v1.44 ql/time/calendars/thailand.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/thailand.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Matthias Groncki
// Copyright (C) 2023 Skandinaviska Enskilda Banken AB (publ)
// Copyright (C) 2023, 2024 Skandinaviska Enskilda Banken AB (publ)

///|
pub struct Thailand {
  base : @time.CalendarImplBase
}

///|
let thailand_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Thailand::new() -> Thailand {
  { base: thailand_shared_base, }
}

///|
pub fn Thailand::base(self : Thailand) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Thailand::name(_ : Thailand) -> String {
  "Thailand stock exchange"
}

///|
pub fn Thailand::is_weekend(_ : Thailand, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Thailand::is_business_day(self : Thailand, date : @time.Date) -> Bool {
  let weekday = date.weekday()
  if self.is_weekend(weekday) {
    return false
  }
  let (year, month, day) = date.year_month_day()
  let monday = weekday == @time.Monday
  let recurring_holiday = match month {
    1 => day == 1 || (monday && (day == 3 || (day == 2 && year != 2024)))
    4 =>
      day == 6 ||
      (monday && (day == 7 || day == 8)) ||
      (
        year != 2020 &&
        (
          (day >= 13 && day <= 15) ||
          (day == 16 && (monday || weekday == @time.Tuesday))
        )
      )
    5 =>
      day == 1 ||
      (monday && (day == 2 || day == 3)) ||
      (year >= 2019 && (day == 4 || (monday && (day == 5 || day == 6))))
    6 => year >= 2019 && (day == 3 || (monday && (day == 4 || day == 5)))
    7 => year >= 2017 && (day == 28 || (monday && (day == 29 || day == 30)))
    8 => day == 12 || (monday && (day == 13 || day == 14))
    10 =>
      (year >= 2017 && (day == 13 || (monday && (day == 14 || day == 15)))) ||
      (year != 2021 && (day == 23 || (monday && (day == 24 || day == 25))))
    12 =>
      day == 5 ||
      day == 10 ||
      day == 31 ||
      (monday && (day == 6 || day == 7 || day == 11 || day == 12))
    _ => false
  }
  !recurring_holiday && !thailand_dated_holiday(year, month, day)
}

///|
fn thailand_dated_holiday(year : Int32, month : Int32, day : Int32) -> Bool {
  match year {
    2000 =>
      match (month, day) {
        (2, 21) | (5, 5) | (5, 17) | (7, 17) | (10, 23) => true
        _ => false
      }
    2001 =>
      match (month, day) {
        (2, 8) | (5, 7) | (5, 8) | (7, 6) | (10, 23) => true
        _ => false
      }
    2005 =>
      match (month, day) {
        (2, 23) | (5, 5) | (5, 23) | (7, 1) | (7, 22) | (10, 24) => true
        _ => false
      }
    2006 =>
      match (month, day) {
        (2, 13)
        | (4, 19)
        | (5, 5)
        | (5, 12)
        | (6, 12)
        | (6, 13)
        | (7, 11)
        | (10, 23) => true
        _ => false
      }
    2007 =>
      match (month, day) {
        (3, 5) | (5, 7) | (5, 31) | (7, 30) | (10, 23) | (12, 24) => true
        _ => false
      }
    2008 =>
      match (month, day) {
        (2, 21) | (5, 5) | (5, 19) | (7, 1) | (7, 17) | (10, 23) => true
        _ => false
      }
    2009 =>
      match (month, day) {
        (1, 2)
        | (2, 9)
        | (5, 5)
        | (5, 8)
        | (7, 1)
        | (7, 6)
        | (7, 7)
        | (10, 23) => true
        _ => false
      }
    2010 =>
      match (month, day) {
        (3, 1)
        | (5, 5)
        | (5, 20)
        | (5, 21)
        | (5, 28)
        | (7, 1)
        | (7, 26)
        | (8, 13)
        | (10, 25) => true
        _ => false
      }
    2011 =>
      match (month, day) {
        (2, 18) | (5, 5) | (5, 16) | (5, 17) | (7, 1) | (7, 15) | (10, 24) =>
          true
        _ => false
      }
    2012 =>
      match (month, day) {
        (1, 3) | (3, 7) | (4, 9) | (5, 7) | (6, 4) | (8, 2) | (10, 23) => true
        _ => false
      }
    2013 =>
      match (month, day) {
        (2, 25) | (5, 6) | (5, 24) | (7, 1) | (7, 22) | (10, 23) | (12, 30) =>
          true
        _ => false
      }
    2014 =>
      match (month, day) {
        (2, 14) | (5, 5) | (5, 13) | (7, 1) | (7, 11) | (8, 11) | (10, 23) =>
          true
        _ => false
      }
    2015 =>
      match (month, day) {
        (1, 2)
        | (3, 4)
        | (5, 4)
        | (5, 5)
        | (6, 1)
        | (7, 1)
        | (7, 30)
        | (10, 23) => true
        _ => false
      }
    2016 =>
      match (month, day) {
        (2, 22)
        | (5, 5)
        | (5, 6)
        | (5, 20)
        | (7, 1)
        | (7, 18)
        | (7, 19)
        | (10, 24) => true
        _ => false
      }
    2017 =>
      match (month, day) {
        (2, 13) | (5, 10) | (7, 10) | (10, 23) | (10, 26) => true
        _ => false
      }
    2018 =>
      match (month, day) {
        (3, 1) | (5, 29) | (7, 27) | (10, 23) => true
        _ => false
      }
    2019 =>
      match (month, day) {
        (2, 19) | (5, 6) | (5, 20) | (7, 16) => true
        _ => false
      }
    2020 =>
      match (month, day) {
        (2, 10) | (5, 6) | (7, 6) | (7, 27) | (9, 4) | (9, 7) | (12, 11) => true
        _ => false
      }
    2021 =>
      match (month, day) {
        (2, 12) | (2, 26) | (5, 26) | (7, 26) | (9, 24) | (10, 22) => true
        _ => false
      }
    2022 =>
      match (month, day) {
        (2, 16) | (5, 16) | (7, 13) | (7, 29) | (10, 14) | (10, 24) => true
        _ => false
      }
    2023 =>
      match (month, day) {
        (3, 6) | (5, 5) | (6, 5) | (8, 1) | (10, 23) | (12, 29) => true
        _ => false
      }
    2024 =>
      match (month, day) {
        (2, 26) | (4, 8) | (4, 12) | (5, 6) | (5, 22) | (7, 22) | (10, 23) =>
          true
        _ => false
      }
    2025 =>
      match (month, day) {
        (2, 12) | (4, 7) | (5, 5) | (5, 12) | (7, 10) | (10, 23) => true
        _ => false
      }
    _ => false
  }
}

///|
pub impl @time.CalendarImpl for Thailand with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Thailand with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Thailand with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Thailand with fn is_business_day(self, date) {
  self.is_business_day(date)
}
