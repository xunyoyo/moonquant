// Ported from QuantLib v1.44 ql/time/calendars/argentina.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/argentina.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 StatPro Italia srl

///|
#derive(Eq)
pub(all) enum ArgentinaMarket {
  Merval
}

///|
pub struct Argentina {
  base : @time.CalendarImplBase
}

///|
let argentina_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Argentina::new(market~ : ArgentinaMarket = Merval) -> Argentina {
  match market {
    Merval => { base: argentina_base, }
  }
}

///|
pub fn Argentina::base(self : Argentina) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Argentina::name(_ : Argentina) -> String {
  "Buenos Aires stock exchange"
}

///|
pub fn Argentina::is_weekend(_ : Argentina, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Argentina::is_business_day(self : Argentina, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  !(self.is_weekend(weekday) ||
  (day == 1 && month == 1) ||
  day_of_year == easter_monday - 4 ||
  day_of_year == easter_monday - 3 ||
  ((day == 1 || day == 25) && month == 5) ||
  (day >= 15 && day <= 21 && weekday == @time.Monday && month == 6) ||
  (day == 9 && month == 7) ||
  (day >= 15 && day <= 21 && weekday == @time.Monday && month == 8) ||
  (
    (day == 10 || day == 11 || day == 12 || day == 15 || day == 16) &&
    weekday == @time.Monday &&
    month == 10
  ) ||
  (
    (
      day == 8 ||
      day == 24 ||
      day == 31 ||
      (day == 30 && weekday == @time.Friday)
    ) &&
    month == 12
  ))
}

///|
pub impl @time.CalendarImpl for Argentina with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Argentina with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Argentina with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Argentina with fn is_business_day(self, date) {
  self.is_business_day(date)
}
