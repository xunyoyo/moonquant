// Ported from QuantLib v1.44 ql/time/calendars/saudiarabia.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/saudiarabia.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 FIMAT Group
// Copyright (C) 2007, 2011 StatPro Italia srl

///|
#derive(Eq)
pub(all) enum SaudiArabiaMarket {
  Tadawul
}

///|
pub struct SaudiArabia {
  base : @time.CalendarImplBase
  market : SaudiArabiaMarket
}

///|
let saudi_arabia_tadawul_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn SaudiArabia::new(market~ : SaudiArabiaMarket = Tadawul) -> SaudiArabia {
  { base: saudi_arabia_tadawul_base, market, }
}

///|
pub fn SaudiArabia::base(self : SaudiArabia) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn SaudiArabia::name(_ : SaudiArabia) -> String {
  "Tadawul"
}

///|
pub fn SaudiArabia::is_weekend(
  _ : SaudiArabia,
  weekday : @time.Weekday,
) -> Bool {
  weekday == @time.Friday || weekday == @time.Saturday
}

///|
fn saudi_eid_adha(year : Int32, month : Int32, day : Int32) -> Bool {
  match (year, month, day) {
    (1998, 4, 6..<=11)
    | (1999, 3, 26..<=31)
    | (2000, 3, 15..<=20)
    | (2001, 3, 4..<=9) => true
    (2002, 2, 22..<=27)
    | (2003, 2, 11..<=16)
    | (2004, 1, 31..<=31)
    | (2004, 2, 1..<=5) => true
    (2005, 1, 20..<=25)
    | (2006, 1, 9..<=14)
    | (2006, 12, 30..<=31)
    | (2007, 1, 1..<=4) => true
    (2007, 12, 19..<=24)
    | (2008, 12, 7..<=12)
    | (2009, 11, 26..<=30)
    | (2009, 12, 1)
    | (2010, 11, 15..<=20) => true
    (2011, 11, 5..<=10)
    | (2012, 10, 25..<=31)
    | (2012, 11, 1..<=3)
    | (2013, 10, 11..<=19) => true
    (2014, 10, 3..<=11)
    | (2015, 9, 22..<=27)
    | (2016, 9, 10..<=15)
    | (2017, 8, 31..<=31) => true
    (2017, 9, 1..<=5)
    | (2018, 8, 22..<=27)
    | (2019, 8, 11..<=16)
    | (2020, 7, 30..<=31) => true
    (2020, 8, 1..<=4)
    | (2021, 7, 19..<=24)
    | (2022, 7, 9..<=14)
    | (2023, 6, 23..<=30) => true
    (2023, 7, 1..<=1)
    | (2024, 6, 14..<=22)
    | (2025, 6, 5..<=10)
    | (2026, 5, 22..<=30) => true
    (2027, 5, 16..<=20) | (2028, 5, 3..<=9) | (2029, 4, 22..<=26) => true
    _ => false
  }
}

///|
fn saudi_eid_fitr(year : Int32, month : Int32, day : Int32) -> Bool {
  match (year, month, day) {
    (2001, 12, 15..<=20) | (2002, 12, 4..<=9) | (2003, 11, 24..<=29) => true
    (2004, 11, 12..<=17) | (2005, 11, 2..<=7) | (2006, 10, 22..<=27) => true
    (2007, 10, 11..<=16) | (2008, 9, 29..<=30) | (2008, 10, 1..<=4) => true
    (2009, 9, 19..<=24)
    | (2010, 9, 9..<=14)
    | (2011, 8, 29..<=31)
    | (2011, 9, 1..<=3) => true
    (2012, 8, 16..<=24)
    | (2013, 8, 6..<=12)
    | (2014, 7, 25..<=31)
    | (2014, 8, 1..<=3) => true
    (2015, 7, 18..<=21)
    | (2016, 7, 5..<=10)
    | (2017, 6, 24..<=29)
    | (2018, 6, 14..<=19) => true
    (2019, 6, 3..<=8)
    | (2020, 5, 23..<=28)
    | (2021, 5, 12..<=17)
    | (2022, 5, 1..<=6) => true
    (2023, 4, 17..<=25)
    | (2024, 4, 4..<=14)
    | (2025, 3, 27..<=31)
    | (2025, 4, 1..<=2) => true
    (2026, 3, 17..<=23)
    | (2027, 3, 7..<=11)
    | (2028, 2, 27..<=29)
    | (2028, 3, 1..<=2) => true
    (2029, 2, 12..<=18) => true
    _ => false
  }
}

///|
fn saudi_pre_2013_weekend(
  month : Int32,
  day : Int32,
  year : Int32,
  weekday : @time.Weekday,
) -> Bool {
  let before_change = year < 2013 ||
    (year == 2013 && (month < 6 || (month == 6 && day < 29)))
  if before_change {
    weekday == @time.Thursday || weekday == @time.Friday
  } else {
    weekday == @time.Friday || weekday == @time.Saturday
  }
}

///|
pub fn SaudiArabia::is_business_day(_ : SaudiArabia, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let holiday = saudi_pre_2013_weekend(month, day, year, weekday) ||
    saudi_eid_adha(year, month, day) ||
    saudi_eid_fitr(year, month, day) ||
    (day == 23 && month == 9) ||
    (
      (day == 22 || ((day == 23 || day == 24) && weekday == @time.Sunday)) &&
      month == 2 &&
      year >= 2022
    ) ||
    (day == 26 && month == 2 && year == 2011) ||
    (day == 19 && month == 3 && year == 2011)
  !holiday
}

///|
pub impl @time.CalendarImpl for SaudiArabia with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for SaudiArabia with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for SaudiArabia with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for SaudiArabia with fn is_business_day(self, date) {
  self.is_business_day(date)
}
