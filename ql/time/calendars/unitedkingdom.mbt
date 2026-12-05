// Ported from QuantLib v1.44 ql/time/calendars/unitedkingdom.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/unitedkingdom.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
pub(all) enum Market {
  Settlement
  Exchange
  Metals
}

///|
pub struct UnitedKingdom {
  base : @time.CalendarImplBase
  market : Market
}

///|
let uk_settlement_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let uk_exchange_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let uk_metals_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn UnitedKingdom::new(market~ : Market = Settlement) -> UnitedKingdom {
  let base = match market {
    Settlement => uk_settlement_shared_base
    Exchange => uk_exchange_shared_base
    Metals => uk_metals_shared_base
  }
  { base, market, }
}

///|
pub fn UnitedKingdom::base(self : UnitedKingdom) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn UnitedKingdom::name(self : UnitedKingdom) -> String {
  match self.market {
    Settlement => "UK settlement"
    Exchange => "London stock exchange"
    Metals => "London metals exchange"
  }
}

///|
pub fn UnitedKingdom::is_weekend(
  _ : UnitedKingdom,
  weekday : @time.Weekday,
) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn UnitedKingdom::is_business_day(
  self : UnitedKingdom,
  date : @time.Date,
) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let day_of_year = date.day_of_year()
  let easter_monday = uk_easter_monday(year)
  !(self.is_weekend(weekday) ||
  (
    (day == 1 || ((day == 2 || day == 3) && weekday == @time.Monday)) &&
    month == 1
  ) ||
  day_of_year == easter_monday - 3 ||
  day_of_year == easter_monday ||
  is_bank_holiday(day, weekday, month, year) ||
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
  (day == 31 && month == 12 && year == 1999))
}

///|
fn is_bank_holiday(
  day : Int32,
  weekday : @time.Weekday,
  month : Int32,
  year : Int32,
) -> Bool {
  (
    day <= 7 &&
    weekday == @time.Monday &&
    month == 5 &&
    year != 1995 &&
    year != 2020
  ) ||
  (day == 8 && month == 5 && (year == 1995 || year == 2020)) ||
  (
    day >= 25 &&
    weekday == @time.Monday &&
    month == 5 &&
    year != 2002 &&
    year != 2012 &&
    year != 2022
  ) ||
  ((day == 3 || day == 4) && month == 6 && year == 2002) ||
  ((day == 4 || day == 5) && month == 6 && year == 2012) ||
  ((day == 2 || day == 3) && month == 6 && year == 2022) ||
  (day >= 25 && weekday == @time.Monday && month == 8) ||
  (day == 29 && month == 4 && year == 2011) ||
  (day == 19 && month == 9 && year == 2022) ||
  (day == 8 && month == 5 && year == 2023)
}

///|
fn uk_easter_monday(year : Int32) -> Int32 {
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
  uk_day_of_year(year, month, day) + 1
}

///|
fn uk_day_of_year(year : Int32, month : Int32, day : Int32) -> Int32 {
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
  (if month > 2 && uk_is_leap_year(year) { 1 } else { 0 })
}

///|
fn uk_is_leap_year(year : Int32) -> Bool {
  year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
}

///|
pub impl @time.CalendarImpl for UnitedKingdom with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for UnitedKingdom with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for UnitedKingdom with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for UnitedKingdom with fn is_business_day(
  self,
  date,
) {
  self.is_business_day(date)
}
