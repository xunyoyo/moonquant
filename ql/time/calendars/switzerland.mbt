// Ported from QuantLib v1.44 ql/time/calendars/switzerland.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/switzerland.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
pub struct Switzerland {
  base : @time.CalendarImplBase
}

///|
let switzerland_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Switzerland::new() -> Switzerland {
  { base: switzerland_base, }
}

///|
pub fn Switzerland::base(self : Switzerland) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Switzerland::name(_ : Switzerland) -> String {
  "Switzerland"
}

///|
pub fn Switzerland::is_weekend(
  _ : Switzerland,
  weekday : @time.Weekday,
) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Switzerland::is_business_day(
  self : Switzerland,
  date : @time.Date,
) -> Bool {
  let (year, month, day) = date.year_month_day()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  !(self.is_weekend(date.weekday()) ||
  ((day == 1 || day == 2) && month == 1) ||
  day_of_year == easter_monday - 3 ||
  day_of_year == easter_monday ||
  day_of_year == easter_monday + 38 ||
  day_of_year == easter_monday + 49 ||
  (day == 1 && month == 5) ||
  (day == 1 && month == 8) ||
  ((day == 25 || day == 26) && month == 12))
}

///|
pub impl @time.CalendarImpl for Switzerland with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Switzerland with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Switzerland with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Switzerland with fn is_business_day(self, date) {
  self.is_business_day(date)
}
