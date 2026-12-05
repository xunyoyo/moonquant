// Ported from QuantLib v1.44 ql/time/calendars/hungary.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/hungary.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
pub struct Hungary {
  base : @time.CalendarImplBase
}

///|
let hungary_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Hungary::new() -> Hungary {
  { base: hungary_shared_base, }
}

///|
pub fn Hungary::base(self : Hungary) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Hungary::name(_ : Hungary) -> String {
  "Hungary"
}

///|
pub fn Hungary::is_weekend(_ : Hungary, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Hungary::is_business_day(self : Hungary, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let em = calendar_easter_monday(year)
  !(self.is_weekend(date.weekday()) ||
  (date.day_of_year() == em - 3 && year >= 2017) ||
  date.day_of_year() == em ||
  date.day_of_year() == em + 49 ||
  (day == 1 && month == 1) ||
  (day == 15 && month == 3) ||
  (day == 1 && month == 5) ||
  (day == 20 && month == 8) ||
  (day == 23 && month == 10) ||
  (day == 1 && month == 11) ||
  (day == 25 && month == 12) ||
  (day == 26 && month == 12))
}

///|
pub impl @time.CalendarImpl for Hungary with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Hungary with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Hungary with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Hungary with fn is_business_day(self, date) {
  self.is_business_day(date)
}
