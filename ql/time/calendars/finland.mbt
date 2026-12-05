// Ported from QuantLib v1.44 ql/time/calendars/finland.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/finland.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
pub struct Finland {
  base : @time.CalendarImplBase
}

///|
let finland_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Finland::new() -> Finland {
  { base: finland_shared_base, }
}

///|
pub fn Finland::base(self : Finland) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Finland::name(_ : Finland) -> String {
  "Finland"
}

///|
pub fn Finland::is_weekend(_ : Finland, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Finland::is_business_day(self : Finland, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let em = calendar_easter_monday(year)
  !(self.is_weekend(weekday) ||
  (day == 1 && month == 1) ||
  (day == 6 && month == 1) ||
  date.day_of_year() == em - 3 ||
  date.day_of_year() == em ||
  date.day_of_year() == em + 38 ||
  (day == 1 && month == 5) ||
  (weekday == @time.Friday && day >= 19 && day <= 25 && month == 6) ||
  (day == 6 && month == 12) ||
  (day == 24 && month == 12) ||
  (day == 25 && month == 12) ||
  (day == 26 && month == 12))
}

///|
pub impl @time.CalendarImpl for Finland with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Finland with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Finland with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Finland with fn is_business_day(self, date) {
  self.is_business_day(date)
}
