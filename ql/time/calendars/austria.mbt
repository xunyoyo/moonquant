// Ported from QuantLib v1.44 ql/time/calendars/austria.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/austria.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2004 StatPro Italia srl

///|
#derive(Eq)
pub(all) enum AustriaMarket {
  Settlement
  Exchange
}

///|
pub struct Austria {
  base : @time.CalendarImplBase
  market : AustriaMarket
}

///|
let austria_settlement_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let austria_exchange_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// The market enum excludes unknown markets at compile time (K0036).
pub fn Austria::new(market~ : AustriaMarket = Settlement) -> Austria {
  let base = match market {
    Settlement => austria_settlement_base
    Exchange => austria_exchange_base
  }
  { base, market, }
}

///|
pub fn Austria::base(self : Austria) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Austria::name(self : Austria) -> String {
  match self.market {
    Settlement => "Austrian settlement"
    Exchange => "Vienna stock exchange"
  }
}

///|
pub fn Austria::is_weekend(_ : Austria, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Austria::is_business_day(self : Austria, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  if self.is_weekend(date.weekday()) ||
    (day == 1 && month == 1) ||
    day_of_year == easter_monday ||
    day_of_year == easter_monday + 49 ||
    (day == 1 && month == 5) ||
    (day == 26 && month == 10 && year >= 1967) ||
    (day == 12 && month == 11 && year >= 1919 && year <= 1934) ||
    ((day == 25 || day == 26) && month == 12) {
    return false
  }
  match self.market {
    Settlement =>
      !((day == 6 && month == 1) ||
      day_of_year == easter_monday + 38 ||
      day_of_year == easter_monday + 59 ||
      (day == 15 && month == 8) ||
      (day == 1 && month == 11) ||
      (day == 8 && month == 12))
    Exchange =>
      !(day_of_year == easter_monday - 3 ||
      ((day == 24 || day == 31) && month == 12))
  }
}

///|
pub impl @time.CalendarImpl for Austria with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Austria with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Austria with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Austria with fn is_business_day(self, date) {
  self.is_business_day(date)
}
