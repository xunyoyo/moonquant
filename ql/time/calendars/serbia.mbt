// Ported from QuantLib v1.44 ql/time/calendars/serbia.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/serbia.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 SoftSolution srl

///|
/// Markets supported by the Belgrade stock exchange calendar.
#derive(Eq)
pub(all) enum SerbiaMarket {
  BSE
}

///|
/// Holiday calendar for the Belgrade stock exchange.
pub struct Serbia {
  base : @time.CalendarImplBase
}

///|
let serbia_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// Creates a calendar sharing holiday overrides with other instances of this market.
/// The market enum admits only the supported market (K0036).
pub fn Serbia::new(market~ : SerbiaMarket = BSE) -> Serbia {
  ignore(market)
  { base: serbia_base, }
}

///|
pub fn Serbia::base(self : Serbia) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Serbia::name(_ : Serbia) -> String {
  "Belgrade stock exchange"
}

///|
pub fn Serbia::is_weekend(_ : Serbia, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Serbia::is_business_day(self : Serbia, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  // QuantLib uses Western Easter for this exchange.
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  !(self.is_weekend(weekday) ||
  ((day == 1 || day == 2 || day == 7) && month == 1) ||
  ((day == 15 || day == 16) && month == 2) ||
  // February 15 and 16 are both weekend days when February 17 is Monday.
  (day == 17 && month == 2 && weekday == @time.Monday) ||
  (day_of_year == easter_monday - 3 && year >= 2016) ||
  day_of_year == easter_monday ||
  (day == 1 && month == 5) ||
  (day == 11 && month == 11) ||
  (day == 31 && month == 12))
}

///|
pub impl @time.CalendarImpl for Serbia with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Serbia with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Serbia with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Serbia with fn is_business_day(self, date) {
  self.is_business_day(date)
}
