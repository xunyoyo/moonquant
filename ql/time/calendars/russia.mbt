// Ported from QuantLib v1.44 ql/time/calendars/russia.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/russia.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 StatPro Italia srl
// Copyright (C) 2015 Dmitri Nesteruk

///|
#derive(Eq)
pub(all) enum RussiaMarket {
  Settlement
  MOEX
}

///|
pub struct Russia {
  base : @time.CalendarImplBase
  market : RussiaMarket
}

///|
let russia_settlement_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let russia_moex_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Russia::new(market~ : RussiaMarket = Settlement) -> Russia {
  let base = match market {
    Settlement => russia_settlement_base
    MOEX => russia_moex_base
  }
  { base, market, }
}

///|
pub fn Russia::base(self : Russia) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Russia::name(self : Russia) -> String {
  if self.market == RussiaMarket::Settlement {
    "Russian settlement"
  } else {
    "Moscow exchange"
  }
}

///|
pub fn Russia::is_weekend(_ : Russia, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
fn russia_extra_holiday(year : Int32, month : Int32, day : Int32) -> Bool {
  match (year, month, day) {
    (2017, 2, 24) | (2017, 5, 8) | (2017, 11, 6) => true
    (2018, 3, 9)
    | (2018, 4, 30)
    | (2018, 5, 2)
    | (2018, 6, 11)
    | (2018, 12, 31) => true
    (2019, 5, 2) | (2019, 5, 3) | (2019, 5, 10) => true
    (2020, 3, 30)
    | (2020, 3, 31)
    | (2020, 4, 1)
    | (2020, 4, 2)
    | (2020, 4, 3)
    | (2020, 5, 4)
    | (2020, 5, 5) => true
    _ => false
  }
}

///|
fn russia_working_weekend(year : Int32, month : Int32, day : Int32) -> Bool {
  match (year, month, day) {
    (2012, 3, 11)
    | (2012, 4, 28)
    | (2012, 5, 5)
    | (2012, 5, 12)
    | (2012, 6, 9) => true
    (2016, 2, 20) | (2018, 4, 28) | (2018, 6, 9) | (2018, 12, 29) => true
    _ => false
  }
}

///|
fn russia_moex_extra_holiday(year : Int32, month : Int32, day : Int32) -> Bool {
  match (year, month, day) {
    (2012, 1, 2) | (2012, 3, 9) | (2012, 4, 30) | (2012, 6, 11) => true
    (2013, 1, 1..<=4) | (2013, 1, 7) => true
    (2014, 1, 1..<=3) | (2014, 1, 7) => true
    (2015, 1, 1..<=2) | (2015, 1, 7) => true
    (2016, 1, 1)
    | (2016, 1, 7..<=8)
    | (2016, 5, 2..<=3)
    | (2016, 6, 13)
    | (2016, 12, 30) => true
    (2017, 1, 2) | (2017, 5, 8) => true
    (2018, 1, 1..<=2) | (2018, 1, 8) | (2018, 12, 31) => true
    (2019, 1, 1..<=2) | (2019, 1, 7) | (2019, 12, 31) => true
    (2020, 1, 1..<=2)
    | (2020, 1, 7)
    | (2020, 2, 24)
    | (2020, 6, 24)
    | (2020, 7, 1) => true
    _ => false
  }
}

///|
pub fn Russia::is_business_day(
  self : Russia,
  date : @time.Date,
) -> Bool raise @base.QlError {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  if self.market == RussiaMarket::MOEX {
    if year < 2012 {
      return @base.ql_fail("MOEX calendar for the year \{year} does not exist.")
    }
    if russia_working_weekend(year, month, day) {
      return true
    }
    let holiday = self.is_weekend(weekday) ||
      (day == 23 && month == 2) ||
      (
        (day == 8 || ((day == 9 || day == 10) && weekday == @time.Monday)) &&
        month == 3
      ) ||
      (day == 1 && month == 5) ||
      (
        (day == 9 || ((day == 10 || day == 11) && weekday == @time.Monday)) &&
        month == 5
      ) ||
      (day == 12 && month == 6) ||
      (
        (day == 4 || ((day == 5 || day == 6) && weekday == @time.Monday)) &&
        month == 11
      ) ||
      (day == 31 && month == 12) ||
      russia_moex_extra_holiday(year, month, day)
    return !holiday
  }
  let jan_holiday = (year <= 2005 && day <= 2 && month == 1) ||
    (year >= 2005 && day <= 5 && month == 1) ||
    (year == 2012 && day == 6 && month == 1)
  let holiday = self.is_weekend(weekday) ||
    jan_holiday ||
    (
      (day == 7 || ((day == 8 || day == 9) && weekday == @time.Monday)) &&
      month == 1
    ) ||
    (
      (day == 23 || ((day == 24 || day == 25) && weekday == @time.Monday)) &&
      month == 2
    ) ||
    (
      (day == 8 || ((day == 9 || day == 10) && weekday == @time.Monday)) &&
      month == 3
    ) ||
    (
      (day == 1 || ((day == 2 || day == 3) && weekday == @time.Monday)) &&
      month == 5
    ) ||
    (
      (day == 9 || ((day == 10 || day == 11) && weekday == @time.Monday)) &&
      month == 5
    ) ||
    (
      (day == 12 || ((day == 13 || day == 14) && weekday == @time.Monday)) &&
      month == 6
    ) ||
    (
      (day == 4 || ((day == 5 || day == 6) && weekday == @time.Monday)) &&
      month == 11
    ) ||
    russia_extra_holiday(year, month, day)
  !holiday
}

///|
pub impl @time.CalendarImpl for Russia with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Russia with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Russia with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Russia with fn is_business_day(self, date) {
  self.is_business_day(date)
}
