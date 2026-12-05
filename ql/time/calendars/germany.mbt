// Ported from QuantLib v1.44 ql/time/calendars/germany.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/germany.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano

///|
#derive(Eq)
pub(all) enum GermanyMarket {
  Settlement
  FrankfurtStockExchange
  Xetra
  Eurex
  Euwax
}

///|
pub struct Germany {
  base : @time.CalendarImplBase
  market : GermanyMarket
}

///|
let germany_settlement_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let germany_frankfurt_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let germany_xetra_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let germany_eurex_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let germany_euwax_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Germany::new(
  market~ : GermanyMarket = FrankfurtStockExchange,
) -> Germany {
  let base = match market {
    Settlement => germany_settlement_base
    FrankfurtStockExchange => germany_frankfurt_base
    Xetra => germany_xetra_base
    Eurex => germany_eurex_base
    Euwax => germany_euwax_base
  }
  { base, market, }
}

///|
pub fn Germany::base(self : Germany) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Germany::name(self : Germany) -> String {
  match self.market {
    Settlement => "German settlement"
    FrankfurtStockExchange => "Frankfurt stock exchange"
    Xetra => "Xetra"
    Eurex => "Eurex"
    Euwax => "Euwax"
  }
}

///|
pub fn Germany::is_weekend(_ : Germany, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Germany::is_business_day(self : Germany, date : @time.Date) -> Bool {
  let weekday = date.weekday()
  let day = date.day()
  let month = date.month()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(date.year())
  let settlement_only = self.market == GermanyMarket::Settlement &&
    (
      day_of_year == easter_monday + 38 ||
      day_of_year == easter_monday + 49 ||
      day_of_year == easter_monday + 59 ||
      (day == 3 && month == 10)
    )
  let eurex_new_year_eve = self.market == GermanyMarket::Eurex &&
    day == 31 &&
    month == 12
  let euwax_whit_monday = self.market == GermanyMarket::Euwax &&
    day_of_year == easter_monday + 49
  !(self.is_weekend(weekday) ||
  (day == 1 && month == 1) ||
  day_of_year == easter_monday - 3 ||
  day_of_year == easter_monday ||
  (day == 1 && month == 5) ||
  settlement_only ||
  eurex_new_year_eve ||
  euwax_whit_monday ||
  (day == 24 && month == 12) ||
  (day == 25 && month == 12) ||
  (day == 26 && month == 12))
}

///|
pub impl @time.CalendarImpl for Germany with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Germany with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Germany with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Germany with fn is_business_day(self, date) {
  self.is_business_day(date)
}
