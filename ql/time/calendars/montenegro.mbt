// Ported from QuantLib v1.44 ql/time/calendars/montenegro.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/montenegro.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 SoftSolution srl

///|
/// Markets supported by the Montenegro Stock Exchange calendar.
#derive(Eq)
pub(all) enum MontenegroMarket {
  MNSE
}

///|
/// Holiday calendar for the Montenegro Stock Exchange.
pub struct Montenegro {
  base : @time.CalendarImplBase
}

///|
let montenegro_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// Creates a calendar sharing holiday overrides with other instances of this market.
/// The market enum admits only the supported market (K0036).
pub fn Montenegro::new(market~ : MontenegroMarket = MNSE) -> Montenegro {
  ignore(market)
  { base: montenegro_base, }
}

///|
pub fn Montenegro::base(self : Montenegro) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Montenegro::name(_ : Montenegro) -> String {
  "Montenegro Stock Exchange"
}

///|
pub fn Montenegro::is_weekend(_ : Montenegro, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Montenegro::is_business_day(
  self : Montenegro,
  date : @time.Date,
) -> Bool {
  let (_, month, day) = date.year_month_day()
  let weekday = date.weekday()
  !(self.is_weekend(weekday) ||
  ((day == 1 || day == 2) && month == 1) ||
  ((day == 1 || day == 2) && month == 5) ||
  ((day == 21 || day == 22) && month == 5) ||
  ((day == 13 || day == 14) && month == 7) ||
  ((day == 13 || day == 14) && month == 11))
}

///|
pub impl @time.CalendarImpl for Montenegro with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Montenegro with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Montenegro with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Montenegro with fn is_business_day(self, date) {
  self.is_business_day(date)
}
