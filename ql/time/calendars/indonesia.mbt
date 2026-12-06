// Ported from QuantLib v1.44 ql/time/calendars/indonesia.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/indonesia.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2007, 2008, 2009, 2010, 2011 StatPro Italia srl

///|
#derive(Eq)
pub(all) enum IndonesiaMarket {
  BEJ
  JSX
  IDX
}

///|
pub struct Indonesia {
  base : @time.CalendarImplBase
}

///|
let indonesia_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// The C++ implementation shares one calendar implementation across all markets.
/// The market enum mirrors the C++ values (K0036).
pub fn Indonesia::new(market~ : IndonesiaMarket = IDX) -> Indonesia {
  match market {
    BEJ | JSX | IDX => { base: indonesia_base, }
  }
}

///|
pub fn Indonesia::base(self : Indonesia) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Indonesia::name(_ : Indonesia) -> String {
  "Jakarta stock exchange"
}

///|
pub fn Indonesia::is_weekend(_ : Indonesia, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Indonesia::is_business_day(
  self : Indonesia,
  date : @time.Date,
) -> Bool raise @base.QlError {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let day_of_year = date.day_of_year()
  let easter_monday = @time.WesternImpl::easter_monday(year)
  !(self.is_weekend(weekday) ||
  (day == 1 && month == 1) ||
  day_of_year == easter_monday - 3 ||
  day_of_year == easter_monday + 38 ||
  (day == 1 && month == 5 && year >= 2014) ||
  (day == 1 && month == 6 && year >= 2017) ||
  (day == 17 && month == 8) ||
  (day == 25 && month == 12) ||
  indonesia_dated_holiday(year, month, day))
}

///|
fn indonesia_dated_holiday(year : Int32, month : Int32, day : Int32) -> Bool {
  if year == 2005 &&
    (
      (day == 21 && month == 1) ||
      (day == 9 && month == 2) ||
      (day == 10 && month == 2) ||
      (day == 11 && month == 3) ||
      (day == 22 && month == 4) ||
      (day == 24 && month == 5) ||
      (day == 2 && month == 9) ||
      ((day == 3 || day == 4) && month == 11) ||
      ((day == 2 || day == 7 || day == 8) && month == 11) ||
      (day == 26 && month == 12)
    ) {
    return true
  }
  if year == 2006 &&
    (
      (day == 10 && month == 1) ||
      (day == 31 && month == 1) ||
      (day == 30 && month == 3) ||
      (day == 10 && month == 4) ||
      (day == 21 && month == 8) ||
      ((day == 24 || day == 25) && month == 10) ||
      ((day == 23 || day == 26 || day == 27) && month == 10)
    ) {
    return true
  }
  if year == 2007 &&
    (
      (day == 19 && month == 3) ||
      (day == 1 && month == 6) ||
      (day == 20 && month == 12) ||
      (day == 18 && month == 5) ||
      ((day == 12 || day == 15 || day == 16) && month == 10) ||
      ((day == 21 || day == 24) && month == 10)
    ) {
    return true
  }
  if year == 2008 &&
    (
      ((day == 10 || day == 11) && month == 1) ||
      ((day == 7 || day == 8) && month == 2) ||
      (day == 7 && month == 3) ||
      (day == 20 && month == 3) ||
      (day == 20 && month == 5) ||
      (day == 30 && month == 7) ||
      (day == 18 && month == 8) ||
      (day == 30 && month == 9) ||
      ((day == 1 || day == 2 || day == 3) && month == 10) ||
      (day == 8 && month == 12) ||
      (day == 29 && month == 12) ||
      (day == 31 && month == 12)
    ) {
    return true
  }
  if year == 2009 &&
    (
      (day == 2 && month == 1) ||
      (day == 26 && month == 1) ||
      (day == 9 && month == 3) ||
      (day == 26 && month == 3) ||
      (day == 9 && month == 4) ||
      (day == 20 && month == 7) ||
      (day >= 18 && day <= 23 && month == 9) ||
      (day == 27 && month == 11) ||
      (day == 18 && month == 12) ||
      (day == 24 && month == 12) ||
      (day == 31 && month == 12)
    ) {
    return true
  }
  if year == 2010 &&
    (
      (day == 26 && month == 2) ||
      (day == 16 && month == 3) ||
      (day == 28 && month == 5) ||
      (day >= 8 && day <= 14 && month == 9) ||
      (day == 17 && month == 11) ||
      (day == 7 && month == 12) ||
      (day == 24 && month == 12) ||
      (day == 31 && month == 12)
    ) {
    return true
  }
  if year == 2011 &&
    (
      (day == 3 && month == 2) ||
      (day == 15 && month == 2) ||
      (day == 17 && month == 5) ||
      (day == 29 && month == 6) ||
      (day >= 29 && month == 8) ||
      (day <= 2 && month == 9) ||
      (day == 26 && month == 12)
    ) {
    return true
  }
  if year == 2012 &&
    (
      (day == 23 && month == 1) ||
      (day == 23 && month == 3) ||
      (day >= 20 && day <= 22 && month == 8) ||
      (day == 26 && month == 10) ||
      (day >= 15 && day <= 16 && month == 11) ||
      (day == 24 && month == 12) ||
      (day == 31 && month == 12)
    ) {
    return true
  }
  if year == 2013 &&
    (
      (day == 24 && month == 1) ||
      (day == 12 && month == 3) ||
      (day == 6 && month == 6) ||
      (day >= 5 && day <= 9 && month == 8) ||
      (day >= 14 && day <= 15 && month == 10) ||
      (day == 5 && month == 11) ||
      (day == 26 && month == 12) ||
      (day == 31 && month == 12)
    ) {
    return true
  }
  if year == 2014 &&
    (
      (day == 14 && month == 1) ||
      (day == 31 && month == 1) ||
      (day == 31 && month == 3) ||
      (day == 15 && month == 5) ||
      (day == 27 && month == 5) ||
      (day == 29 && month == 5) ||
      ((day >= 28 && month == 7) || (day == 1 && month == 8)) ||
      (day == 26 && month == 12) ||
      (day == 31 && month == 12)
    ) {
    return true
  }
  if year == 2015 &&
    (
      (day == 19 && month == 2) ||
      (day == 2 && month == 6) ||
      ((day == 16 || day == 17) && month == 7) ||
      ((day == 20 || day == 21) && month == 7) ||
      (day == 24 && month == 9) ||
      (day == 14 && month == 10) ||
      (day == 9 && month == 12) ||
      (day == 24 && month == 12) ||
      (day == 31 && month == 12)
    ) {
    return true
  }
  if year == 2016 &&
    (
      (day == 8 && month == 2) ||
      (day == 9 && month == 3) ||
      (day == 6 && month == 5) ||
      (day >= 4 && day <= 8 && month == 7) ||
      (day == 12 && month == 9) ||
      (day == 12 && month == 12) ||
      (day == 26 && month == 12)
    ) {
    return true
  }
  if year == 2017 &&
    (
      (day == 2 && month == 1) ||
      (day == 15 && month == 2) ||
      (day == 28 && month == 3) ||
      (day == 19 && month == 4) ||
      (day == 24 && month == 4) ||
      (day == 11 && month == 5) ||
      (day == 23 && month == 6) ||
      (day >= 26 && day <= 30 && month == 6) ||
      (day == 1 && month == 9) ||
      (day == 21 && month == 9) ||
      (day == 1 && month == 12) ||
      (day == 26 && month == 12)
    ) {
    return true
  }
  if year == 2018 &&
    (
      (day == 16 && month == 2) ||
      (day == 29 && month == 5) ||
      (day >= 11 && day <= 15 && month == 6) ||
      ((day == 18 || day == 19) && month == 6) ||
      (day == 22 && month == 8) ||
      (day == 11 && month == 9) ||
      (day == 20 && month == 11) ||
      (day == 24 && month == 12) ||
      (day == 31 && month == 12)
    ) {
    return true
  }
  if year == 2019 &&
    (
      (day == 5 && month == 2) ||
      (day == 7 && month == 3) ||
      (day == 3 && month == 4) ||
      (day == 17 && month == 4) ||
      (day >= 3 && day <= 7 && month == 6) ||
      (day == 24 && month == 12) ||
      (day == 31 && month == 12)
    ) {
    return true
  }
  if year == 2020 &&
    (
      (day == 25 && month == 3) ||
      (day == 7 && month == 5) ||
      (day == 22 && month == 5) ||
      (day == 25 && month == 5) ||
      (day == 31 && month == 7) ||
      (day == 20 && month == 8) ||
      (day == 21 && month == 8) ||
      (day == 28 && month == 10) ||
      (day == 29 && month == 10) ||
      (day == 30 && month == 10) ||
      (day == 9 && month == 12) ||
      (day == 24 && month == 12) ||
      (day == 31 && month == 12)
    ) {
    return true
  }
  if year == 2021 &&
    (
      (day == 12 && month == 2) ||
      (day == 11 && month == 3) ||
      (day == 12 && month == 5) ||
      (day == 14 && month == 5) ||
      (day == 26 && month == 5) ||
      (day == 20 && month == 7) ||
      (day == 11 && month == 8) ||
      (day == 20 && month == 10) ||
      (day == 31 && month == 12)
    ) {
    return true
  }
  if year == 2022 &&
    (
      (day == 1 && month == 2) ||
      (day == 28 && month == 2) ||
      (day == 3 && month == 3) ||
      ((day == 2 || day == 3) && month == 5) ||
      (day == 16 && month == 5)
    ) {
    return true
  }
  if year == 2023 &&
    (
      (day == 23 && month == 1) ||
      (day == 22 && month == 3) ||
      (day == 23 && month == 3) ||
      (day >= 19 && day <= 21 && month == 4) ||
      ((day == 24 || day == 25) && month == 4) ||
      (day == 2 && month == 6) ||
      (day == 28 && month == 6) ||
      (day == 29 && month == 6) ||
      (day == 30 && month == 6) ||
      (day == 19 && month == 7) ||
      (day == 28 && month == 9) ||
      (day == 26 && month == 12)
    ) {
    return true
  }
  if year == 2024 &&
    (
      (day == 8 && month == 2) ||
      (day == 9 && month == 2) ||
      (day == 14 && month == 2) ||
      (day == 11 && month == 3) ||
      (day == 12 && month == 3) ||
      (day >= 8 && day <= 12 && month == 4) ||
      (day == 15 && month == 4) ||
      (day == 10 && month == 5) ||
      (day == 23 && month == 5) ||
      (day == 24 && month == 5) ||
      (day == 17 && month == 6) ||
      (day == 18 && month == 6) ||
      (day == 16 && month == 9) ||
      (day == 27 && month == 11) ||
      (day == 26 && month == 12) ||
      (day == 31 && month == 12)
    ) {
    return true
  }
  if year == 2025 &&
    (
      (day == 27 && month == 1) ||
      (day == 28 && month == 1) ||
      (day == 29 && month == 1) ||
      (day == 28 && month == 3) ||
      (day == 31 && month == 3) ||
      (day >= 1 && day <= 4 && month == 4) ||
      (day == 7 && month == 4) ||
      (day == 12 && month == 5) ||
      (day == 13 && month == 5) ||
      (day == 30 && month == 5) ||
      (day == 6 && month == 6) ||
      (day == 9 && month == 6) ||
      (day == 27 && month == 6) ||
      (day == 5 && month == 9) ||
      (day == 26 && month == 12) ||
      (day == 31 && month == 12)
    ) {
    return true
  }
  if year == 2026 &&
    (
      (day == 16 && month == 1) ||
      (day == 16 && month == 2) ||
      (day == 17 && month == 2) ||
      (day == 18 && month == 3) ||
      (day == 19 && month == 3) ||
      (day == 20 && month == 3) ||
      ((day == 23 || day == 24) && month == 3) ||
      (day == 15 && month == 5) ||
      (day == 27 && month == 5) ||
      (day == 28 && month == 5) ||
      (day == 16 && month == 6) ||
      (day == 25 && month == 8) ||
      (day == 24 && month == 12) ||
      (day == 31 && month == 12)
    ) {
    return true
  }
  false
}

///|
pub impl @time.CalendarImpl for Indonesia with fn base(self) {
  self.base
}

///|
pub impl @time.CalendarImpl for Indonesia with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Indonesia with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Indonesia with fn is_business_day(self, date) raise @base.QlError {
  self.is_business_day(date)
}
