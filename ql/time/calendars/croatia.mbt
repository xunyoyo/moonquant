// Ported from QuantLib v1.44 ql/time/calendars/croatia.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/croatia.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 SoftSolution srl

///|
/// Markets supported by the Zagreb stock exchange calendar.
#derive(Eq)
pub(all) enum CroatiaMarket {
  ZSE
}

///|
/// Holiday calendar for the Zagreb stock exchange.
pub struct Croatia {
  base : @time.CalendarImplBase
}

///|
let croatia_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// Creates a calendar sharing holiday overrides with other instances of this market.
/// The market enum admits only the supported market (K0036).
pub fn Croatia::new(market~ : CroatiaMarket = ZSE) -> Croatia {
  ignore(market)
  { base: croatia_base, }
}

///|
pub fn Croatia::base(self : Croatia) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Croatia::name(_ : Croatia) -> String {
  "Zagreb stock exchange"
}

///|
pub fn Croatia::is_weekend(_ : Croatia, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Croatia::is_business_day(self : Croatia, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  !(self.is_weekend(weekday) ||
  (day == 1 && month == 1) ||
  (day == 6 && month == 1) ||
  (day_of_year == easter_monday - 3 && year >= 2016) ||
  day_of_year == easter_monday ||
  (day == 1 && month == 5) ||
  (day == 30 && month == 5) ||
  day_of_year == easter_monday + 59 ||
  (day == 22 && month == 6) ||
  (day == 5 && month == 8) ||
  (day == 15 && month == 8) ||
  (day == 18 && month == 11) ||
  ((day == 24 || day == 25 || day == 26 || day == 31) && month == 12))
}

///|
pub impl @time.CalendarImpl for Croatia with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Croatia with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Croatia with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Croatia with fn is_business_day(self, date) {
  self.is_business_day(date)
}
