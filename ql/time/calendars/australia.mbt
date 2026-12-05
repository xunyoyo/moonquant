// Ported from QuantLib v1.44 ql/time/calendars/australia.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/australia.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
#derive(Eq)
pub(all) enum AustraliaMarket {
  Settlement
  ASX
}

///|
pub struct Australia {
  base : @time.CalendarImplBase
  market : AustraliaMarket
}

///|
let australia_settlement_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let australia_asx_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Australia::new(market~ : AustraliaMarket = Settlement) -> Australia {
  let base = match market {
    Settlement => australia_settlement_base
    ASX => australia_asx_base
  }
  { base, market, }
}

///|
pub fn Australia::base(self : Australia) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Australia::name(self : Australia) -> String {
  match self.market {
    Settlement => "Australia settlement"
    ASX => "Australia exchange"
  }
}

///|
pub fn Australia::is_weekend(_ : Australia, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Australia::is_business_day(self : Australia, date : @time.Date) -> Bool {
  let weekday = date.weekday()
  let day = date.day()
  let month = date.month()
  let year = date.year()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  let settlement_only = self.market == AustraliaMarket::Settlement &&
    (
      (day <= 7 && weekday == @time.Monday && month == 8) ||
      (day <= 7 && weekday == @time.Monday && month == 10)
    )
  !(self.is_weekend(weekday) ||
  (
    (day == 1 || ((day == 2 || day == 3) && weekday == @time.Monday)) &&
    month == 1
  ) ||
  (
    (day == 26 || ((day == 27 || day == 28) && weekday == @time.Monday)) &&
    month == 1
  ) ||
  day_of_year == easter_monday - 3 ||
  day_of_year == easter_monday ||
  (day == 25 && month == 4) ||
  (day > 7 && day <= 14 && weekday == @time.Monday && month == 6) ||
  settlement_only ||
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
  ) ||
  (day == 22 && month == 9 && year == 2022))
}

///|
pub impl @time.CalendarImpl for Australia with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Australia with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Australia with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Australia with fn is_business_day(self, date) {
  self.is_business_day(date)
}

///|
fn calendar_easter_monday(year : Int32) -> Int32 {
  let a = year % 19
  let b = year / 100
  let c = year % 100
  let d = b / 4
  let e = b % 4
  let f = (b + 8) / 25
  let g = (b - f + 1) / 3
  let h = (19 * a + b - d - g + 15) % 30
  let i = c / 4
  let k = c % 4
  let l = (32 + 2 * e + 2 * i - h - k) % 7
  let m = (a + 11 * h + 22 * l) / 451
  let month = (h + l - 7 * m + 114) / 31
  let day = (h + l - 7 * m + 114) % 31 + 1
  calendar_easter_day_of_year(year, month, day) + 1
}

///|
fn calendar_easter_day_of_year(
  year : Int32,
  month : Int32,
  day : Int32,
) -> Int32 {
  let days_before_month = match month {
    1 => 0
    2 => 31
    3 => 59
    4 => 90
    5 => 120
    6 => 151
    7 => 181
    8 => 212
    9 => 243
    10 => 273
    11 => 304
    _ => 334
  }
  days_before_month +
  day +
  (if month > 2 && year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) {
    1
  } else {
    0
  })
}
