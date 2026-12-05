// Ported from QuantLib v1.44 ql/time/calendars/norway.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/norway.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
pub struct Norway {
  base : @time.CalendarImplBase
}

///|
let norway_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Norway::new() -> Norway {
  { base: norway_shared_base, }
}

///|
pub fn Norway::base(self : Norway) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Norway::name(_ : Norway) -> String {
  "Norway"
}

///|
pub fn Norway::is_weekend(_ : Norway, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Norway::is_business_day(self : Norway, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let em = calendar_easter_monday(year)
  let dd = date.day_of_year()
  !(self.is_weekend(date.weekday()) ||
  dd == em - 4 ||
  dd == em - 3 ||
  dd == em ||
  dd == em + 38 ||
  dd == em + 49 ||
  (day == 1 && month == 1) ||
  (day == 1 && month == 5) ||
  (day == 17 && month == 5) ||
  (day == 24 && month == 12 && year >= 2002) ||
  (day == 25 && month == 12) ||
  (day == 26 && month == 12))
}

///|
pub impl @time.CalendarImpl for Norway with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Norway with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Norway with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Norway with fn is_business_day(self, date) {
  self.is_business_day(date)
}
