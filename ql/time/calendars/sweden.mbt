// Ported from QuantLib v1.44 ql/time/calendars/sweden.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/sweden.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
pub struct Sweden {
  base : @time.CalendarImplBase
}

///|
let sweden_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Sweden::new() -> Sweden {
  { base: sweden_shared_base, }
}

///|
pub fn Sweden::base(self : Sweden) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Sweden::name(_ : Sweden) -> String {
  "Sweden"
}

///|
pub fn Sweden::is_weekend(_ : Sweden, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Sweden::is_business_day(self : Sweden, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let em = calendar_easter_monday(year)
  let dd = date.day_of_year()
  !(self.is_weekend(weekday) ||
  dd == em - 3 ||
  dd == em ||
  dd == em + 38 ||
  (dd == em + 49 && year < 2005) ||
  (day == 1 && month == 1) ||
  (day == 6 && month == 1) ||
  (day == 1 && month == 5) ||
  (day == 6 && month == 6 && year >= 2005) ||
  (weekday == @time.Friday && day >= 19 && day <= 25 && month == 6) ||
  (day == 24 && month == 12) ||
  (day == 25 && month == 12) ||
  (day == 26 && month == 12) ||
  (day == 31 && month == 12))
}

///|
pub impl @time.CalendarImpl for Sweden with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Sweden with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Sweden with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Sweden with fn is_business_day(self, date) {
  self.is_business_day(date)
}
