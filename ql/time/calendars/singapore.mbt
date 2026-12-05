// Ported from QuantLib v1.44 ql/time/calendars/singapore.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/singapore.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 FIMAT Group
// Copyright (C) 2007, 2008, 2009, 2010 StatPro Italia srl
// Copyright (C) 2024 Skandinaviska Enskilda Banken AB (publ)

///|
#derive(Eq)
pub(all) enum SingaporeMarket {
  SGX
}

///|
pub struct Singapore {
  base : @time.CalendarImplBase
}

///|
let singapore_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Singapore::new(market~ : SingaporeMarket = SGX) -> Singapore {
  match market {
    SGX => { base: singapore_base, }
  }
}

///|
pub fn Singapore::base(self : Singapore) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Singapore::name(_ : Singapore) -> String {
  "Singapore exchange"
}

///|
pub fn Singapore::is_weekend(_ : Singapore, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Singapore::is_business_day(self : Singapore, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let monday = weekday == @time.Monday
  let easter_monday = calendar_easter_monday(year)
  !(self.is_weekend(weekday) ||
  ((day == 1 || (day == 2 && monday)) && month == 1) ||
  date.day_of_year() == easter_monday - 3 ||
  (day == 1 && month == 5) ||
  ((day == 9 || (day == 10 && monday)) && month == 8) ||
  (day == 25 && month == 12) ||
  singapore_dated_holiday(year, month, day))
}

///|
// The dated SGX holidays and one-off closures listed in QuantLib.
fn singapore_dated_holiday(year : Int32, month : Int32, day : Int32) -> Bool {
  match (year, month, day) {
    (2004, 1, 22 | 23)
    | (2004, 2, 1 | 2)
    | (2004, 6, 2)
    | (2004, 11, 11 | 14 | 15) => true
    (2005, 1, 21) | (2005, 2, 9 | 10) | (2005, 5, 22) | (2005, 11, 1 | 3) =>
      true
    (2006, 1, 10 | 30 | 31) | (2006, 5, 12) | (2006, 10, 24) => true
    (2007, 1, 2)
    | (2007, 2, 19 | 20)
    | (2007, 5, 31)
    | (2007, 10, 13)
    | (2007, 11, 8)
    | (2007, 12, 20) => true
    (2008, 2, 7 | 8) | (2008, 5, 18) | (2008, 10, 1 | 28) | (2008, 12, 8) =>
      true
    (2009, 1, 26 | 27) | (2009, 5, 9) | (2009, 9, 21) | (2009, 11, 16 | 27) =>
      true
    (2010, 1, 15 | 16) | (2010, 5, 28) | (2010, 9, 10) | (2010, 11, 5 | 17) =>
      true
    (2012, 1, 23 | 24)
    | (2012, 5, 5)
    | (2012, 8, 20)
    | (2012, 10, 26)
    | (2012, 11, 13) => true
    (2013, 2, 11 | 12)
    | (2013, 5, 24)
    | (2013, 8, 8)
    | (2013, 10, 15)
    | (2013, 11, 2) => true
    (2014, 1, 31)
    | (2014, 2, 1)
    | (2014, 5, 13)
    | (2014, 7, 28)
    | (2014, 10, 6 | 23) => true
    (2019, 2, 5 | 6)
    | (2019, 5, 20)
    | (2019, 6, 5)
    | (2019, 8, 12)
    | (2019, 10, 28) => true
    (2020, 1, 27) | (2020, 5, 7 | 25) | (2020, 7, 31) | (2020, 11, 14) => true
    (2021, 2, 12) | (2021, 5, 13 | 26) | (2021, 7, 20) | (2021, 11, 4) => true
    (2022, 2, 1 | 2)
    | (2022, 5, 2 | 3 | 16)
    | (2022, 7, 11)
    | (2022, 10, 24)
    | (2022, 12, 26) => true
    (2023, 1, 23 | 24)
    | (2023, 4, 22)
    | (2023, 6, 2 | 29)
    | (2023, 9, 1)
    | (2023, 11, 13) => true
    (2024, 2, 12)
    | (2024, 4, 10)
    | (2024, 5, 22)
    | (2024, 6, 17)
    | (2024, 10, 31) => true
    (2025, 1, 29 | 30) | (2025, 3, 31) | (2025, 5, 12) | (2025, 10, 20) => true
    (2026, 2, 17 | 18)
    | (2026, 3, 20)
    | (2026, 5, 27)
    | (2026, 6, 1)
    | (2026, 11, 9) => true
    (2027, 2, 8) | (2027, 3, 10) | (2027, 5, 17 | 20) | (2027, 10, 28) => true
    _ => false
  }
}

///|
pub impl @time.CalendarImpl for Singapore with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Singapore with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Singapore with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Singapore with fn is_business_day(self, date) {
  self.is_business_day(date)
}
