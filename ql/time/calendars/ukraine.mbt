// Ported from QuantLib v1.44 ql/time/calendars/ukraine.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/ukraine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 StatPro Italia srl

///|
/// Markets supported by the Ukrainian stock exchange calendar.
#derive(Eq)
pub(all) enum UkraineMarket {
  USE
}

///|
/// Holiday calendar for the Ukrainian stock exchange.
pub struct Ukraine {
  base : @time.CalendarImplBase
}

///|
let ukraine_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// Creates a calendar sharing holiday overrides with other instances of this market.
/// The market enum admits only the supported market (K0036).
pub fn Ukraine::new(market~ : UkraineMarket = USE) -> Ukraine {
  ignore(market)
  { base: ukraine_base, }
}

///|
pub fn Ukraine::base(self : Ukraine) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Ukraine::name(_ : Ukraine) -> String {
  "Ukrainian stock exchange"
}

///|
pub fn Ukraine::is_weekend(_ : Ukraine, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Ukraine::is_business_day(self : Ukraine, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_orthodox_easter_monday(year)
  !(self.is_weekend(weekday) ||
  (
    (day == 1 || ((day == 2 || day == 3) && weekday == @time.Monday)) &&
    month == 1
  ) ||
  (
    (day == 7 || ((day == 8 || day == 9) && weekday == @time.Monday)) &&
    month == 1
  ) ||
  (
    (day == 8 || ((day == 9 || day == 10) && weekday == @time.Monday)) &&
    month == 3
  ) ||
  day_of_year == easter_monday ||
  day_of_year == easter_monday + 49 ||
  (
    (day == 1 || day == 2 || (day == 3 && weekday == @time.Monday)) &&
    month == 5
  ) ||
  (
    (day == 9 || ((day == 10 || day == 11) && weekday == @time.Monday)) &&
    month == 5
  ) ||
  (day == 28 && month == 6) ||
  (day == 24 && month == 8) ||
  (day == 14 && month == 10 && year >= 2015))
}

///|
pub impl @time.CalendarImpl for Ukraine with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Ukraine with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Ukraine with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Ukraine with fn is_business_day(self, date) {
  self.is_business_day(date)
}
