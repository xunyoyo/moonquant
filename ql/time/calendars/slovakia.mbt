// Ported from QuantLib v1.44 ql/time/calendars/slovakia.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/slovakia.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 StatPro Italia srl

///|
/// Markets supported by the Bratislava stock exchange calendar.
#derive(Eq)
pub(all) enum SlovakiaMarket {
  BSSE
}

///|
/// Holiday calendar for the Bratislava stock exchange.
pub struct Slovakia {
  base : @time.CalendarImplBase
}

///|
let slovakia_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// Creates a calendar sharing holiday overrides with other instances of this market.
/// The market enum admits only the supported market (K0036).
pub fn Slovakia::new(market~ : SlovakiaMarket = BSSE) -> Slovakia {
  ignore(market)
  { base: slovakia_base, }
}

///|
pub fn Slovakia::base(self : Slovakia) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Slovakia::name(_ : Slovakia) -> String {
  "Bratislava stock exchange"
}

///|
pub fn Slovakia::is_weekend(_ : Slovakia, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Slovakia::is_business_day(self : Slovakia, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  !(self.is_weekend(weekday) ||
  ((day == 1 || day == 6) && month == 1) ||
  day_of_year == easter_monday - 3 ||
  day_of_year == easter_monday ||
  ((day == 1 || day == 8) && month == 5) ||
  (day == 5 && month == 7) ||
  (day == 29 && month == 8) ||
  ((day == 1 || day == 15) && month == 9) ||
  ((day == 1 || day == 17) && month == 11) ||
  ((day == 24 || day == 25 || day == 26) && month == 12) ||
  (day >= 24 && day <= 31 && month == 12 && (year == 2004 || year == 2005)))
}

///|
pub impl @time.CalendarImpl for Slovakia with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Slovakia with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Slovakia with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Slovakia with fn is_business_day(self, date) {
  self.is_business_day(date)
}
