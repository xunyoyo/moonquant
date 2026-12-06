// Ported from QuantLib v1.44 ql/time/calendars/northmacedonia.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/northmacedonia.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 SoftSolution srl

///|
/// Markets supported by the Macedonian Stock Exchange calendar.
#derive(Eq)
pub(all) enum NorthMacedoniaMarket {
  MSE
}

///|
/// Holiday calendar for the Macedonian Stock Exchange.
pub struct NorthMacedonia {
  base : @time.CalendarImplBase
}

///|
let northmacedonia_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// Creates a calendar sharing holiday overrides with other instances of this market.
/// The market enum admits only the supported market (K0036).
pub fn NorthMacedonia::new(
  market~ : NorthMacedoniaMarket = MSE,
) -> NorthMacedonia {
  ignore(market)
  { base: northmacedonia_base, }
}

///|
pub fn NorthMacedonia::base(self : NorthMacedonia) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn NorthMacedonia::name(_ : NorthMacedonia) -> String {
  "Macedonian Stock Exchange"
}

///|
pub fn NorthMacedonia::is_weekend(
  _ : NorthMacedonia,
  weekday : @time.Weekday,
) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn NorthMacedonia::is_business_day(
  self : NorthMacedonia,
  date : @time.Date,
) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_orthodox_easter_monday(year)
  !(self.is_weekend(weekday) ||
  is_eid_al_fitr(date) ||
  is_eid_al_adha(date) ||
  ((day == 1 || day == 7) && month == 1) ||
  day_of_year == easter_monday ||
  ((day == 1 || day == 24) && month == 5) ||
  (day == 2 && month == 8) ||
  (day == 8 && month == 9) ||
  ((day == 11 || day == 23) && month == 10) ||
  (day == 8 && month == 12))
}

///|
pub impl @time.CalendarImpl for NorthMacedonia with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for NorthMacedonia with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for NorthMacedonia with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for NorthMacedonia with fn is_business_day(
  self,
  date,
) {
  self.is_business_day(date)
}
