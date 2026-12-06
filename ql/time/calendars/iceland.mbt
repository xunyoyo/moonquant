// Ported from QuantLib v1.44 ql/time/calendars/iceland.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/iceland.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 StatPro Italia srl

///|
/// Markets supported by the Iceland stock exchange calendar.
#derive(Eq)
pub(all) enum IcelandMarket {
  ICEX
}

///|
/// Holiday calendar for the Iceland stock exchange.
pub struct Iceland {
  base : @time.CalendarImplBase
}

///|
let iceland_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// Creates a calendar sharing holiday overrides with other instances of this market.
/// The market enum admits only the supported market (K0036).
pub fn Iceland::new(market~ : IcelandMarket = ICEX) -> Iceland {
  ignore(market)
  { base: iceland_base, }
}

///|
pub fn Iceland::base(self : Iceland) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Iceland::name(_ : Iceland) -> String {
  "Iceland stock exchange"
}

///|
pub fn Iceland::is_weekend(_ : Iceland, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Iceland::is_business_day(self : Iceland, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  !(self.is_weekend(weekday) ||
  (day == 1 && month == 1) ||
  day_of_year == easter_monday - 4 ||
  day_of_year == easter_monday - 3 ||
  day_of_year == easter_monday ||
  (day >= 19 && day <= 25 && weekday == @time.Thursday && month == 4) ||
  day_of_year == easter_monday + 38 ||
  day_of_year == easter_monday + 49 ||
  (day == 1 && month == 5) ||
  (day == 17 && month == 6) ||
  (day <= 7 && weekday == @time.Monday && month == 8) ||
  ((day == 25 || day == 26) && month == 12))
}

///|
pub impl @time.CalendarImpl for Iceland with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Iceland with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Iceland with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Iceland with fn is_business_day(self, date) {
  self.is_business_day(date)
}
