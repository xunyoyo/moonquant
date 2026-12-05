// Ported from QuantLib v1.44 ql/time/calendars/france.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/france.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2004 StatPro Italia srl

///|
#derive(Eq)
pub(all) enum FranceMarket {
  Settlement
  Exchange
}

///|
pub struct France {
  base : @time.CalendarImplBase
  market : FranceMarket
}

///|
let france_settlement_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let france_exchange_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn France::new(market~ : FranceMarket = Settlement) -> France {
  let base = match market {
    Settlement => france_settlement_base
    Exchange => france_exchange_base
  }
  { base, market, }
}

///|
pub fn France::base(self : France) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn France::name(self : France) -> String {
  match self.market {
    Settlement => "French settlement"
    Exchange => "Paris stock exchange"
  }
}

///|
pub fn France::is_weekend(_ : France, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn France::is_business_day(self : France, date : @time.Date) -> Bool {
  let weekday = date.weekday()
  let day = date.day()
  let month = date.month()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(date.year())
  let settlement_holiday = day_of_year == easter_monday ||
    (day == 8 && month == 5) ||
    (day == 10 && month == 5) ||
    (day == 21 && month == 5) ||
    (day == 14 && month == 7) ||
    (day == 15 && month == 8) ||
    (day == 1 && month == 11) ||
    (day == 11 && month == 11)
  let exchange_holiday = day_of_year == easter_monday - 3 ||
    day_of_year == easter_monday ||
    (day == 24 && month == 12) ||
    (day == 26 && month == 12) ||
    (day == 31 && month == 12)
  !(self.is_weekend(weekday) ||
  (day == 1 && month == 1) ||
  (day == 1 && month == 5) ||
  (day == 25 && month == 12) ||
  (if self.market == FranceMarket::Settlement {
    settlement_holiday
  } else {
    exchange_holiday
  }))
}

///|
pub impl @time.CalendarImpl for France with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for France with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for France with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for France with fn is_business_day(self, date) {
  self.is_business_day(date)
}
