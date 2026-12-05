// Ported from QuantLib v1.44 ql/time/calendars/italy.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/italy.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2004 StatPro Italia srl

///|
#derive(Eq)
pub(all) enum ItalyMarket {
  Settlement
  Exchange
}

///|
pub struct Italy {
  base : @time.CalendarImplBase
  market : ItalyMarket
}

///|
let italy_settlement_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let italy_exchange_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Italy::new(market~ : ItalyMarket = Settlement) -> Italy {
  let base = match market {
    Settlement => italy_settlement_base
    Exchange => italy_exchange_base
  }
  { base, market, }
}

///|
pub fn Italy::base(self : Italy) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Italy::name(self : Italy) -> String {
  match self.market {
    Settlement => "Italian settlement"
    Exchange => "Milan stock exchange"
  }
}

///|
pub fn Italy::is_weekend(_ : Italy, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Italy::is_business_day(self : Italy, date : @time.Date) -> Bool {
  let weekday = date.weekday()
  let day = date.day()
  let month = date.month()
  let year = date.year()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  let settlement_holiday = (day == 6 && month == 1) ||
    (day == 25 && month == 4) ||
    (day == 2 && month == 6 && year >= 2000) ||
    (day == 4 && month == 10 && year >= 2026) ||
    (day == 1 && month == 11) ||
    (day == 8 && month == 12) ||
    (day == 31 && month == 12 && year == 1999)
  let exchange_holiday = day_of_year == easter_monday - 3 ||
    (day == 24 && month == 12) ||
    (day == 31 && month == 12)
  !(self.is_weekend(weekday) ||
  (day == 1 && month == 1) ||
  day_of_year == easter_monday ||
  (day == 1 && month == 5) ||
  (day == 15 && month == 8) ||
  (day == 25 && month == 12) ||
  (day == 26 && month == 12) ||
  (if self.market == ItalyMarket::Settlement {
    settlement_holiday
  } else {
    exchange_holiday
  }))
}

///|
pub impl @time.CalendarImpl for Italy with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Italy with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Italy with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Italy with fn is_business_day(self, date) {
  self.is_business_day(date)
}
