// Ported from QuantLib v1.44 ql/time/calendars/denmark.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/denmark.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 StatPro Italia srl
// Copyright (C) 2022 Skandinaviska Enskilda Banken AB (publ)

///|
pub struct Denmark {
  base : @time.CalendarImplBase
}

///|
let denmark_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Denmark::new() -> Denmark {
  { base: denmark_shared_base, }
}

///|
pub fn Denmark::base(self : Denmark) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Denmark::name(_ : Denmark) -> String {
  "Denmark"
}

///|
pub fn Denmark::is_weekend(_ : Denmark, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Denmark::is_business_day(self : Denmark, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let em = calendar_easter_monday(year)
  let dd = date.day_of_year()
  !(self.is_weekend(date.weekday()) ||
  dd == em - 4 ||
  dd == em - 3 ||
  dd == em ||
  (dd == em + 25 && year <= 2023) ||
  dd == em + 38 ||
  (dd == em + 39 && year >= 2009) ||
  dd == em + 49 ||
  (day == 1 && month == 1) ||
  (day == 5 && month == 6) ||
  (day == 24 && month == 12) ||
  (day == 25 && month == 12) ||
  (day == 26 && month == 12) ||
  (day == 31 && month == 12))
}

///|
pub impl @time.CalendarImpl for Denmark with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Denmark with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Denmark with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Denmark with fn is_business_day(self, date) {
  self.is_business_day(date)
}
