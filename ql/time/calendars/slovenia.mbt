// Ported from QuantLib v1.44 ql/time/calendars/slovenia.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/slovenia.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 SoftSolution srl

///|
/// Markets supported by the Ljubljana stock exchange calendar.
#derive(Eq)
pub(all) enum SloveniaMarket {
  LSE
}

///|
/// Holiday calendar for the Ljubljana stock exchange.
pub struct Slovenia {
  base : @time.CalendarImplBase
}

///|
let slovenia_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// Creates a calendar sharing holiday overrides with other instances of this market.
/// The market enum admits only the supported market (K0036).
pub fn Slovenia::new(market~ : SloveniaMarket = LSE) -> Slovenia {
  ignore(market)
  { base: slovenia_base, }
}

///|
pub fn Slovenia::base(self : Slovenia) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Slovenia::name(_ : Slovenia) -> String {
  "Ljubljana stock exchange"
}

///|
pub fn Slovenia::is_weekend(_ : Slovenia, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Slovenia::is_business_day(self : Slovenia, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  !(self.is_weekend(weekday) ||
  ((day == 1 || day == 2) && month == 1) ||
  day_of_year == easter_monday - 3 ||
  day_of_year == easter_monday ||
  ((day == 1 || day == 2) && month == 5) ||
  (day == 25 && month == 6) ||
  (day == 15 && month == 8) ||
  (day == 31 && month == 10) ||
  ((day == 24 || day == 25 || day == 26 || day == 31) && month == 12))
}

///|
pub impl @time.CalendarImpl for Slovenia with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Slovenia with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Slovenia with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Slovenia with fn is_business_day(self, date) {
  self.is_business_day(date)
}
