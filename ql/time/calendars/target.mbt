// Ported from QuantLib v1.44 ql/time/calendars/target.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/target.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
pub struct TARGET {
  base : @time.CalendarImplBase
}

///|
let target_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn TARGET::new() -> TARGET {
  { base: target_shared_base, }
}

///|
pub fn TARGET::base(self : TARGET) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn TARGET::name(_ : TARGET) -> String {
  "TARGET"
}

///|
pub fn TARGET::is_weekend(_ : TARGET, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn TARGET::is_business_day(self : TARGET, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let easter_monday = target_easter_monday(year)
  let day_of_year = date.day_of_year()
  !(self.is_weekend(date.weekday()) ||
  (day == 1 && month == 1) ||
  (day_of_year == easter_monday - 3 && year >= 2000) ||
  (day_of_year == easter_monday && year >= 2000) ||
  (day == 1 && month == 5 && year >= 2000) ||
  (day == 25 && month == 12) ||
  (day == 26 && month == 12 && year >= 2000) ||
  (day == 31 && month == 12 && (year == 1998 || year == 1999 || year == 2001)))
}

///|
fn target_easter_monday(year : Int32) -> Int32 {
  let a = year % 19
  let b = year / 100
  let c = year % 100
  let d = b / 4
  let e = b % 4
  let f = (b + 8) / 25
  let g = (b - f + 1) / 3
  let h = (19 * a + b - d - g + 15) % 30
  let i = c / 4
  let k = c % 4
  let l = (32 + 2 * e + 2 * i - h - k) % 7
  let m = (a + 11 * h + 22 * l) / 451
  let month = (h + l - 7 * m + 114) / 31
  let day = (h + l - 7 * m + 114) % 31 + 1
  easter_day_of_year(year, month, day) + 1
}

///|
fn easter_day_of_year(year : Int32, month : Int32, day : Int32) -> Int32 {
  let days_before_month = match month {
    1 => 0
    2 => 31
    3 => 59
    4 => 90
    5 => 120
    6 => 151
    7 => 181
    8 => 212
    9 => 243
    10 => 273
    11 => 304
    _ => 334
  }
  days_before_month +
  day +
  (if month > 2 && is_leap_year(year) { 1 } else { 0 })
}

///|
fn is_leap_year(year : Int32) -> Bool {
  year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
}

///|
pub impl @time.CalendarImpl for TARGET with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for TARGET with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for TARGET with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for TARGET with fn is_business_day(self, date) {
  self.is_business_day(date)
}
