// Ported from QuantLib v1.44 ql/time/calendars/mexico.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/mexico.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 StatPro Italia srl
// Copyright (C) 2024 Skandinaviska Enskilda Banken AB (publ)

///|
#derive(Eq)
pub(all) enum MexicoMarket {
  BMV
}

///|
pub struct Mexico {
  base : @time.CalendarImplBase
  market : MexicoMarket
}

///|
let mexico_bmv_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// The market enum excludes unknown markets at compile time (K0036).
pub fn Mexico::new(market~ : MexicoMarket = BMV) -> Mexico {
  { base: mexico_bmv_shared_base, market, }
}

///|
pub fn Mexico::base(self : Mexico) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Mexico::name(_ : Mexico) -> String {
  "Mexican stock exchange"
}

///|
pub fn Mexico::is_weekend(_ : Mexico, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Mexico::is_business_day(self : Mexico, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let em = calendar_easter_monday(year)
  let dd = date.day_of_year()
  !(self.is_weekend(weekday) ||
  (day == 1 && month == 1) ||
  (year <= 2005 && day == 5 && month == 2) ||
  (year >= 2006 && day <= 7 && weekday == @time.Monday && month == 2) ||
  (year <= 2005 && day == 21 && month == 3) ||
  (
    year >= 2006 &&
    day >= 15 &&
    day <= 21 &&
    weekday == @time.Monday &&
    month == 3
  ) ||
  dd == em - 4 ||
  dd == em - 3 ||
  (day == 1 && month == 5) ||
  (day == 16 && month == 9) ||
  (day == 1 && month == 10 && year >= 2024 && (year - 2024) % 6 == 0) ||
  (day == 2 && month == 11) ||
  (year <= 2005 && day == 20 && month == 11) ||
  (
    year >= 2006 &&
    day >= 15 &&
    day <= 21 &&
    weekday == @time.Monday &&
    month == 11
  ) ||
  (day == 12 && month == 12) ||
  (day == 25 && month == 12))
}

///|
pub impl @time.CalendarImpl for Mexico with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Mexico with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Mexico with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Mexico with fn is_business_day(self, date) {
  self.is_business_day(date)
}
