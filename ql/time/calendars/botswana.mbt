// Ported from QuantLib v1.44 ql/time/calendars/botswana.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/botswana.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2017 Francois Botha

///|
pub struct Botswana {
  base : @time.CalendarImplBase
}

///|
let botswana_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Botswana::new() -> Botswana {
  { base: botswana_shared_base, }
}

///|
pub fn Botswana::base(self : Botswana) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Botswana::name(_ : Botswana) -> String {
  "Botswana"
}

///|
pub fn Botswana::is_weekend(_ : Botswana, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Botswana::is_business_day(self : Botswana, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  let holiday = self.is_weekend(weekday) ||
    (
      (
        day == 1 ||
        (day == 2 && weekday == @time.Monday) ||
        (day == 3 && weekday == @time.Tuesday)
      ) &&
      month == 1
    ) ||
    day_of_year == easter_monday - 3 ||
    day_of_year == easter_monday ||
    ((day == 1 || (day == 2 && weekday == @time.Monday)) && month == 5) ||
    day_of_year == easter_monday + 38 ||
    ((day == 1 || (day == 2 && weekday == @time.Monday)) && month == 7) ||
    (day >= 15 && day <= 21 && weekday == @time.Monday && month == 7) ||
    (
      (day == 30 && month == 9) ||
      (day == 1 && weekday == @time.Monday && month == 10)
    ) ||
    (
      (
        day == 1 ||
        (day == 2 && weekday == @time.Monday) ||
        (day == 3 && weekday == @time.Tuesday)
      ) &&
      month == 10
    ) ||
    (day == 25 && month == 12) ||
    ((day == 26 || (day == 27 && weekday == @time.Monday)) && month == 12)
  !holiday
}

///|
pub impl @time.CalendarImpl for Botswana with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Botswana with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Botswana with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Botswana with fn is_business_day(self, date) {
  self.is_business_day(date)
}
