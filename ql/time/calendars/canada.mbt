// Ported from QuantLib v1.44 ql/time/calendars/canada.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/canada.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2007 StatPro Italia srl

///|
#derive(Eq)
pub(all) enum CanadaMarket {
  Settlement
  TSX
}

///|
pub struct Canada {
  base : @time.CalendarImplBase
  market : CanadaMarket
}

///|
let canada_settlement_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let canada_tsx_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Canada::new(market~ : CanadaMarket = Settlement) -> Canada {
  let base = match market {
    Settlement => canada_settlement_base
    TSX => canada_tsx_base
  }
  { base, market, }
}

///|
pub fn Canada::base(self : Canada) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Canada::name(self : Canada) -> String {
  match self.market {
    Settlement => "Canada"
    TSX => "TSX"
  }
}

///|
pub fn Canada::is_weekend(_ : Canada, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Canada::is_business_day(self : Canada, date : @time.Date) -> Bool {
  let weekday = date.weekday()
  let day = date.day()
  let month = date.month()
  let year = date.year()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  let common_holiday = (
      (day == 1 || ((day == 2 || day == 3) && weekday == @time.Monday)) &&
      month == 1
    ) ||
    (
      day >= 15 &&
      day <= 21 &&
      weekday == @time.Monday &&
      month == 2 &&
      year >= 2008
    ) ||
    day_of_year == easter_monday - 3 ||
    (day > 17 && day <= 24 && weekday == @time.Monday && month == 5) ||
    (
      (day == 1 || ((day == 2 || day == 3) && weekday == @time.Monday)) &&
      month == 7
    ) ||
    (day <= 7 && weekday == @time.Monday && month == 8) ||
    (day <= 7 && weekday == @time.Monday && month == 9) ||
    (day > 7 && day <= 14 && weekday == @time.Monday && month == 10) ||
    (
      (
        day == 25 ||
        (day == 27 && (weekday == @time.Monday || weekday == @time.Tuesday))
      ) &&
      month == 12
    ) ||
    (
      (
        day == 26 ||
        (day == 28 && (weekday == @time.Monday || weekday == @time.Tuesday))
      ) &&
      month == 12
    )
  let settlement_holiday = (
      (
        (day == 30 && month == 9) ||
        (day <= 2 && month == 10 && weekday == @time.Monday)
      ) &&
      year >= 2021
    ) ||
    (
      (day == 11 || ((day == 12 || day == 13) && weekday == @time.Monday)) &&
      month == 11
    )
  !(self.is_weekend(weekday) ||
  common_holiday ||
  (self.market == CanadaMarket::Settlement && settlement_holiday))
}

///|
pub impl @time.CalendarImpl for Canada with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Canada with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Canada with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Canada with fn is_business_day(self, date) {
  self.is_business_day(date)
}
