// Ported from QuantLib v1.44 ql/time/calendars/malta.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/malta.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 SoftSolution srl

///|
/// Markets supported by the Malta Stock Exchange calendar.
#derive(Eq)
pub(all) enum MaltaMarket {
  MSE
}

///|
/// Holiday calendar for the Malta Stock Exchange.
pub struct Malta {
  base : @time.CalendarImplBase
}

///|
let malta_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// Creates a calendar sharing holiday overrides with other instances of this market.
/// The market enum admits only the supported market (K0036).
pub fn Malta::new(market~ : MaltaMarket = MSE) -> Malta {
  ignore(market)
  { base: malta_base, }
}

///|
pub fn Malta::base(self : Malta) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Malta::name(_ : Malta) -> String {
  "Malta Stock Exchange"
}

///|
pub fn Malta::is_weekend(_ : Malta, weekday : @time.Weekday) -> Bool {
  weekday == @time.Friday || weekday == @time.Saturday
}

///|
pub fn Malta::is_business_day(self : Malta, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  !(self.is_weekend(weekday) ||
  (day == 1 && month == 1) ||
  (day == 10 && month == 2) ||
  ((day == 19 || day == 31) && month == 3) ||
  day_of_year == easter_monday - 3 ||
  day_of_year == easter_monday ||
  (day == 1 && month == 5) ||
  (day == 29 && month == 6) ||
  (day == 15 && month == 8) ||
  ((day == 8 || day == 21) && month == 9) ||
  (
    (day == 8 || day == 13 || day == 24 || day == 25 || day == 26 || day == 31) &&
    month == 12
  ))
}

///|
pub impl @time.CalendarImpl for Malta with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Malta with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Malta with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Malta with fn is_business_day(self, date) {
  self.is_business_day(date)
}
