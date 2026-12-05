// Ported from QuantLib v1.44 ql/time/calendars/brazil.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/brazil.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Piter Dias
// Copyright (C) 2007 Richard Gomes

///|
#derive(Eq)
pub(all) enum BrazilMarket {
  Settlement
  Exchange
}

///|
pub struct Brazil {
  base : @time.CalendarImplBase
  market : BrazilMarket
}

///|
let brazil_settlement_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let brazil_exchange_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Brazil::new(market~ : BrazilMarket = Settlement) -> Brazil {
  let base = match market {
    Settlement => brazil_settlement_base
    Exchange => brazil_exchange_base
  }
  { base, market, }
}

///|
pub fn Brazil::base(self : Brazil) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Brazil::name(self : Brazil) -> String {
  match self.market {
    Settlement => "Brazil"
    Exchange => "BOVESPA"
  }
}

///|
pub fn Brazil::is_weekend(_ : Brazil, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Brazil::is_business_day(self : Brazil, date : @time.Date) -> Bool {
  let weekday = date.weekday()
  let day = date.day()
  let month = date.month()
  let year = date.year()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  let settlement_holidays = day == 20 && month == 11 && year >= 2024
  let exchange_holidays = (day == 25 && month == 1 && year < 2022) ||
    (day == 9 && month == 7 && year < 2022) ||
    (day == 20 && month == 11 && year >= 2007 && year != 2022 && year != 2023) ||
    (day == 24 && month == 12) ||
    (month == 12 && (day == 31 || (day >= 29 && weekday == @time.Friday)))
  !(weekday == @time.Saturday ||
  weekday == @time.Sunday ||
  (day == 1 && month == 1) ||
  (day == 21 && month == 4) ||
  (day == 1 && month == 5) ||
  (day == 7 && month == 9) ||
  (day == 12 && month == 10) ||
  (day == 2 && month == 11) ||
  (day == 15 && month == 11) ||
  (day == 25 && month == 12) ||
  day_of_year == easter_monday - 3 ||
  day_of_year == easter_monday - 49 ||
  day_of_year == easter_monday - 48 ||
  day_of_year == easter_monday + 59 ||
  (if self.market == BrazilMarket::Settlement {
    settlement_holidays
  } else {
    exchange_holidays
  }))
}

///|
pub impl @time.CalendarImpl for Brazil with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Brazil with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Brazil with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Brazil with fn is_business_day(self, date) {
  self.is_business_day(date)
}
