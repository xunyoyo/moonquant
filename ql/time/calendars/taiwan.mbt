// Ported from QuantLib v1.44 ql/time/calendars/taiwan.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/taiwan.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 FIMAT Group
// Copyright (C) 2005, 2006, 2007, 2008, 2009, 2011 StatPro Italia srl
// Copyright (C) 2023 Skandinaviska Enskilda Banken AB (publ)

///|
#derive(Eq)
pub(all) enum TaiwanMarket {
  TSEC
}

///|
pub struct Taiwan {
  base : @time.CalendarImplBase
}

///|
let taiwan_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Taiwan::new(market~ : TaiwanMarket = TSEC) -> Taiwan {
  match market {
    // QuantLib has a single market. The type mapping follows K0036.
    TSEC => { base: taiwan_base, }
  }
}

///|
pub fn Taiwan::base(self : Taiwan) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Taiwan::name(_ : Taiwan) -> String {
  "Taiwan stock exchange"
}

///|
pub fn Taiwan::is_weekend(_ : Taiwan, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Taiwan::is_business_day(self : Taiwan, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  !(self.is_weekend(weekday) ||
  (day == 1 && month == 1) ||
  (day == 28 && month == 2) ||
  (day == 1 && month == 5) ||
  (day == 10 && month == 10) ||
  taiwan_dated_holiday(year, month, day))
}

///|
fn taiwan_dated_holiday(year : Int32, month : Int32, day : Int32) -> Bool {
  match year {
    2002 => (day >= 9 && day <= 17 && month == 2) || (day == 5 && month == 4)
    2003 =>
      ((day >= 31 && month == 1) || (day <= 5 && month == 2)) ||
      (day == 4 && month == 6) ||
      (day == 11 && month == 9)
    2004 =>
      (day >= 21 && day <= 26 && month == 1) ||
      (day == 22 && month == 6) ||
      (day == 28 && month == 9)
    2005 =>
      (day >= 6 && day <= 13 && month == 2) ||
      (day == 5 && month == 4) ||
      (day == 2 && month == 5)
    2006 =>
      ((day >= 28 && month == 1) || (day <= 5 && month == 2)) ||
      (day == 5 && month == 4) ||
      (day == 31 && month == 5) ||
      (day == 6 && month == 10)
    2007 =>
      (day >= 17 && day <= 25 && month == 2) ||
      (day == 5 && month == 4) ||
      (day == 6 && month == 4) ||
      (day == 18 && month == 6) ||
      (day == 19 && month == 6) ||
      (day == 24 && month == 9) ||
      (day == 25 && month == 9)
    2008 => (day >= 4 && day <= 11 && month == 2) || (day == 4 && month == 4)
    2009 =>
      (day == 2 && month == 1) ||
      (day >= 24 && month == 1) ||
      (day == 4 && month == 4) ||
      ((day == 28 || day == 29) && month == 5) ||
      (day == 3 && month == 10)
    2010 =>
      (day >= 13 && day <= 21 && month == 1) ||
      (day == 5 && month == 4) ||
      (day == 16 && month == 5) ||
      (day == 22 && month == 9)
    2011 =>
      (day >= 2 && day <= 7 && month == 2) ||
      (day == 4 && month == 4) ||
      (day == 5 && month == 4) ||
      (day == 2 && month == 5) ||
      (day == 6 && month == 6) ||
      (day == 12 && month == 9)
    2012 =>
      (day >= 23 && day <= 27 && month == 1) ||
      (day == 27 && month == 2) ||
      (day == 4 && month == 4) ||
      (day == 1 && month == 5) ||
      (day == 23 && month == 6) ||
      (day == 30 && month == 9) ||
      (day == 31 && month == 12)
    2013 =>
      (day >= 10 && day <= 15 && month == 2) ||
      (day == 4 && month == 4) ||
      (day == 5 && month == 4) ||
      (day == 1 && month == 5) ||
      (day == 12 && month == 6) ||
      (day >= 19 && day <= 20 && month == 9)
    2014 =>
      (day >= 28 && day <= 30 && month == 1) ||
      ((day == 31 && month == 1) || (day <= 4 && month == 2)) ||
      (day == 4 && month == 4) ||
      (day == 5 && month == 4) ||
      (day == 2 && month == 6) ||
      (day == 8 && month == 9)
    2015 =>
      (day == 2 && month == 1) ||
      (day >= 18 && day <= 23 && month == 2) ||
      (day == 27 && month == 2) ||
      (day == 3 && month == 4) ||
      (day == 6 && month == 4) ||
      (day == 19 && month == 6) ||
      (day == 28 && month == 9) ||
      (day == 9 && month == 10)
    2016 =>
      (day >= 8 && day <= 12 && month == 2) ||
      (day == 29 && month == 2) ||
      (day == 4 && month == 4) ||
      (day == 5 && month == 4) ||
      (day == 2 && month == 5) ||
      (day == 9 && month == 6) ||
      (day == 10 && month == 6) ||
      (day == 15 && month == 9) ||
      (day == 16 && month == 9)
    2017 =>
      (day == 2 && month == 1) ||
      ((day >= 27 && month == 1) || (day == 1 && month == 2)) ||
      (day == 27 && month == 2) ||
      (day == 3 && month == 4) ||
      (day == 4 && month == 4) ||
      (day == 29 && month == 5) ||
      (day == 30 && month == 5) ||
      (day == 4 && month == 10) ||
      (day == 9 && month == 10)
    2018 =>
      (day >= 15 && day <= 20 && month == 2) ||
      (day == 4 && month == 4) ||
      (day == 5 && month == 4) ||
      (day == 6 && month == 4) ||
      (day == 18 && month == 6) ||
      (day == 24 && month == 9) ||
      (day == 31 && month == 12)
    2019 =>
      (day >= 4 && day <= 8 && month == 2) ||
      (day == 1 && month == 3) ||
      (day == 4 && month == 4) ||
      (day == 5 && month == 4) ||
      (day == 7 && month == 6) ||
      (day == 13 && month == 9) ||
      (day == 11 && month == 10)
    2020 =>
      (day == 23 && month == 1) ||
      (day >= 24 && day <= 29 && month == 1) ||
      (day == 2 && month == 4) ||
      (day == 3 && month == 4) ||
      (day == 25 && month == 6) ||
      (day == 26 && month == 6) ||
      (day == 1 && month == 10) ||
      (day == 2 && month == 10) ||
      (day == 9 && month == 10)
    2021 =>
      (day == 10 && month == 2) ||
      (day >= 11 && day <= 16 && month == 2) ||
      (day == 1 && month == 3) ||
      (day == 2 && month == 4) ||
      (day == 5 && month == 4) ||
      (day == 30 && month == 4) ||
      (day == 14 && month == 6) ||
      (day == 20 && month == 9) ||
      (day == 21 && month == 9) ||
      (day == 11 && month == 10) ||
      (day == 31 && month == 12)
    2022 =>
      ((day == 31 && month == 1) || (day <= 4 && month == 2)) ||
      (day == 4 && month == 4) ||
      (day == 5 && month == 4) ||
      (day == 2 && month == 5) ||
      (day == 3 && month == 6) ||
      (day == 9 && month == 9)
    2023 =>
      (day == 2 && month == 1) ||
      (day == 20 && month == 1) ||
      (day >= 21 && day <= 24 && month == 1) ||
      (day >= 25 && day <= 27 && month == 1) ||
      (day == 27 && month == 2) ||
      (day == 3 && month == 4) ||
      (day == 4 && month == 4) ||
      (day == 5 && month == 4) ||
      (day == 22 && month == 6) ||
      (day == 23 && month == 6) ||
      (day == 29 && month == 9) ||
      (day == 9 && month == 10)
    2024 =>
      (day == 8 && month == 2) ||
      (day >= 9 && day <= 12 && month == 2) ||
      (day >= 13 && day <= 14 && month == 2) ||
      (day == 4 && month == 4) ||
      (day == 5 && month == 4) ||
      (day == 10 && month == 6) ||
      (day == 17 && month == 9)
    2025 =>
      (day >= 23 && day <= 24 && month == 1) ||
      (day >= 27 && day <= 31 && month == 1) ||
      (day == 3 && month == 4) ||
      (day == 4 && month == 4) ||
      (day == 30 && month == 5) ||
      (day == 6 && month == 10)
    2026 =>
      (day >= 12 && day <= 13 && month == 2) ||
      (day >= 16 && day <= 20 && month == 2) ||
      (day == 27 && month == 2) ||
      (day == 3 && month == 4) ||
      (day == 6 && month == 4) ||
      (day == 19 && month == 6) ||
      (day == 25 && month == 9) ||
      (day == 9 && month == 10)
    _ => false
  }
}

///|
pub impl @time.CalendarImpl for Taiwan with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Taiwan with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Taiwan with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Taiwan with fn is_business_day(self, date) {
  self.is_business_day(date)
}
