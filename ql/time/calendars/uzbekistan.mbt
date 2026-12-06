// Ported from QuantLib v1.44 ql/time/calendars/uzbekistan.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/uzbekistan.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 SoftSolution srl

///|
/// Markets supported by the Uzbekistan Stock Exchange calendar.
#derive(Eq)
pub(all) enum UzbekistanMarket {
  UZSE
}

///|
/// Holiday calendar for the Uzbekistan Stock Exchange.
pub struct Uzbekistan {
  base : @time.CalendarImplBase
}

///|
let uzbekistan_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// Creates a calendar sharing holiday overrides with other instances of this market.
/// The market enum admits only the supported market (K0036).
pub fn Uzbekistan::new(market~ : UzbekistanMarket = UZSE) -> Uzbekistan {
  ignore(market)
  { base: uzbekistan_base, }
}

///|
pub fn Uzbekistan::base(self : Uzbekistan) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Uzbekistan::name(_ : Uzbekistan) -> String {
  "Uzbekistan Stock Exchange"
}

///|
pub fn Uzbekistan::is_weekend(_ : Uzbekistan, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Uzbekistan::is_business_day(
  self : Uzbekistan,
  date : @time.Date,
) -> Bool {
  let (_, month, day) = date.year_month_day()
  let weekday = date.weekday()
  !(self.is_weekend(weekday) ||
  is_eid_al_fitr(date) ||
  is_eid_al_adha(date) ||
  (day == 1 && month == 1) ||
  ((day == 8 || day == 21) && month == 3) ||
  (day == 9 && month == 5) ||
  (day == 1 && month == 9) ||
  (day == 1 && month == 10) ||
  (day == 8 && month == 12))
}

///|
pub impl @time.CalendarImpl for Uzbekistan with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Uzbekistan with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Uzbekistan with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Uzbekistan with fn is_business_day(self, date) {
  self.is_business_day(date)
}
