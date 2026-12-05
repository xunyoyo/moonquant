// Ported from QuantLib v1.44 ql/time/calendars/poland.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/poland.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 StatPro Italia srl

///|
#derive(Eq)
pub(all) enum PolandMarket {
  Settlement
  WSE
}

///|
pub struct Poland {
  base : @time.CalendarImplBase
  market : PolandMarket
}

///|
let poland_settlement_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let poland_wse_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// The market enum excludes unknown markets at compile time (K0036).
pub fn Poland::new(market~ : PolandMarket = Settlement) -> Poland {
  let base = match market {
    Settlement => poland_settlement_shared_base
    WSE => poland_wse_shared_base
  }
  { base, market, }
}

///|
pub fn Poland::base(self : Poland) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Poland::name(self : Poland) -> String {
  match self.market {
    Settlement => "Poland Settlement"
    WSE => "Warsaw stock exchange"
  }
}

///|
pub fn Poland::is_weekend(_ : Poland, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Poland::is_business_day(self : Poland, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let em = calendar_easter_monday(year)
  let dd = date.day_of_year()
  let settlement_holiday = self.is_weekend(date.weekday()) ||
    dd == em ||
    dd == em + 59 ||
    (day == 1 && month == 1) ||
    (day == 6 && month == 1 && year >= 2011) ||
    (day == 1 && month == 5) ||
    (day == 3 && month == 5) ||
    (day == 15 && month == 8) ||
    (day == 1 && month == 11) ||
    (day == 11 && month == 11) ||
    (day == 25 && month == 12) ||
    (day == 26 && month == 12)
  match self.market {
    Settlement => !settlement_holiday
    WSE =>
      !((day == 24 && month == 12) ||
      (day == 31 && month == 12) ||
      settlement_holiday)
  }
}

///|
pub impl @time.CalendarImpl for Poland with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Poland with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Poland with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Poland with fn is_business_day(self, date) {
  self.is_business_day(date)
}
