// Ported from QuantLib v1.44 ql/time/calendars/turkey.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/turkey.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 Sercan Atalik
// Copyright (C) 2010 StatPro Italia srl
// Copyright (C) 2018 Matthias Lungwitz
// Copyright (C) 2022 Skandinaviska Enskilda Banken AB (publ)

///|
pub struct Turkey {
  base : @time.CalendarImplBase
}

///|
let turkey_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Turkey::new() -> Turkey {
  { base: turkey_shared_base, }
}

///|
pub fn Turkey::base(self : Turkey) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Turkey::name(_ : Turkey) -> String {
  "Turkey"
}

///|
pub fn Turkey::is_weekend(_ : Turkey, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
fn turkey_local_holiday(year : Int32, month : Int32, day : Int32) -> Bool {
  match (year, month, day) {
    (2004, 2, 1..<=4) | (2004, 11, 14..<=16) => true
    (2005, 1, 19..<=21) | (2005, 11, 2..<=5) => true
    (2006, 1, 10..<=13) | (2006, 10, 23..<=25) | (2006, 12, 31) => true
    (2007, 1, 1..<=3) | (2007, 10, 12..<=14) | (2007, 12, 20..<=23) => true
    (2008, 9, 30) | (2008, 10, 1..<=2) | (2008, 12, 8..<=11) => true
    (2009, 9, 20..<=22) | (2009, 11, 27..<=30) => true
    (2010, 9, 9..<=11) | (2010, 11, 16..<=19) => true
    (2011, 10, 1) | (2011, 11, 9..<=13) => true
    (2012, 8, 18..<=21) | (2012, 10, 24..<=28) => true
    (2013, 8, 7..<=10) | (2013, 10, 14..<=18) | (2013, 10, 28) => true
    (2014, 7, 27..<=30) | (2014, 10, 4..<=7) | (2014, 10, 29) => true
    (2015, 7, 17..<=19) | (2015, 10, 24..<=27) => true
    (2016, 7, 5..<=7) | (2016, 9, 12..<=15) => true
    (2017, 6, 25..<=27) | (2017, 9, 1..<=4) => true
    (2018, 6, 15..<=17) | (2018, 8, 21..<=24) => true
    (2019, 6, 4..<=6) | (2019, 8, 11..<=14) => true
    (2020, 5, 24..<=26) | (2020, 7, 31) | (2020, 8, 1..<=3) => true
    (2021, 5, 13..<=15) | (2021, 7, 20..<=23) => true
    (2022, 5, 2..<=4) | (2022, 7, 9..<=12) => true
    (2023, 4, 21..<=23) | (2023, 6, 28..<=30) => true
    (2024, 4, 10..<=12) | (2024, 6, 17..<=19) => true
    (2025, 3, 31) | (2025, 4, 1..<=2) | (2025, 6, 6..<=9) => true
    (2026, 3, 20..<=22) | (2026, 5, 26..<=29) => true
    (2027, 3, 10..<=12) | (2027, 5, 16..<=19) => true
    (2028, 2, 27..<=29) | (2028, 5, 4..<=7) => true
    (2029, 2, 15..<=17) | (2029, 4, 23..<=26) => true
    (2030, 2, 5..<=7) | (2030, 4, 13..<=16) => true
    (2031, 1, 25..<=27) | (2031, 4, 2..<=5) => true
    (2032, 1, 14..<=16) | (2032, 3, 21..<=24) => true
    (2033, 1, 3..<=5) | (2033, 3, 11..<=14) | (2033, 12, 23) => true
    (2034, 2, 28) | (2034, 3, 1..<=3) | (2034, 12, 12..<=14) => true
    _ => false
  }
}

///|
pub fn Turkey::is_business_day(self : Turkey, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let holiday = self.is_weekend(date.weekday()) ||
    (day == 1 && month == 1) ||
    (day == 23 && month == 4) ||
    (day == 1 && month == 5) ||
    (day == 19 && month == 5) ||
    (day == 15 && month == 7 && year >= 2017) ||
    (day == 30 && month == 8) ||
    (day == 29 && month == 10) ||
    turkey_local_holiday(year, month, day)
  !holiday
}

///|
pub impl @time.CalendarImpl for Turkey with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Turkey with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Turkey with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Turkey with fn is_business_day(self, date) {
  self.is_business_day(date)
}
