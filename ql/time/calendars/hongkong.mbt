// Ported from QuantLib v1.44 ql/time/calendars/hongkong.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/hongkong.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 FIMAT Group
// Copyright (C) 2007, 2009, 2010, 2011 StatPro Italia srl

///|
/// The Hong Kong calendar supports the Hong Kong stock exchange.
#derive(Eq)
pub(all) enum HongKongMarket {
  HKEx
}

///|
pub struct HongKong {
  base : @time.CalendarImplBase
}

///|
let hongkong_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// Creates a Hong Kong stock exchange calendar. The market enum admits only
/// the supported market (K0036).
pub fn HongKong::new(market~ : HongKongMarket = HKEx) -> HongKong {
  ignore(market)
  { base: hongkong_shared_base, }
}

///|
pub fn HongKong::base(self : HongKong) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn HongKong::name(_ : HongKong) -> String {
  "Hong Kong stock exchange"
}

///|
pub fn HongKong::is_weekend(_ : HongKong, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn HongKong::is_business_day(self : HongKong, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  !(self.is_weekend(weekday) ||
  ((day == 1 || (day == 2 && weekday == @time.Monday)) && month == 1) ||
  day_of_year == easter_monday - 3 ||
  day_of_year == easter_monday ||
  ((day == 1 || (day == 2 && weekday == @time.Monday)) && month == 5) ||
  ((day == 1 || (day == 2 && weekday == @time.Monday)) && month == 7) ||
  ((day == 1 || (day == 2 && weekday == @time.Monday)) && month == 10) ||
  (day == 25 && month == 12) ||
  (day == 26 && month == 12) ||
  hongkong_dated_holiday(year, month, day))
}

///|
/// The dated closures and one-off holidays listed by QuantLib for the HKEx.
fn hongkong_dated_holiday(year : Int32, month : Int32, day : Int32) -> Bool {
  match (year, month, day) {
    (2004, 1, 22 | 23 | 24)
    | (2004, 4, 5)
    | (2004, 5, 26)
    | (2004, 6, 22)
    | (2004, 9, 29)
    | (2004, 10, 22) => true
    (2005, 2, 9 | 10 | 11)
    | (2005, 4, 5)
    | (2005, 5, 16)
    | (2005, 6, 11)
    | (2005, 9, 19)
    | (2005, 10, 11) => true
    (2006, 1, 28 | 29 | 30 | 31)
    | (2006, 4, 5)
    | (2006, 5, 5 | 31)
    | (2006, 10, 7 | 30) => true
    (2007, 2, 17 | 18 | 19 | 20)
    | (2007, 4, 5)
    | (2007, 5, 24)
    | (2007, 6, 19)
    | (2007, 9, 26)
    | (2007, 10, 19) => true
    (2008, 2, 7 | 8 | 9)
    | (2008, 4, 4)
    | (2008, 5, 12)
    | (2008, 6, 9)
    | (2008, 9, 15)
    | (2008, 10, 7) => true
    (2009, 1, 26 | 27 | 28)
    | (2009, 4, 4)
    | (2009, 5, 2 | 28)
    | (2009, 10, 3 | 26) => true
    (2010, 2, 15 | 16)
    | (2010, 4, 6)
    | (2010, 5, 21)
    | (2010, 6, 16)
    | (2010, 9, 23) => true
    (2011, 2, 3 | 4)
    | (2011, 4, 5)
    | (2011, 5, 10)
    | (2011, 6, 6)
    | (2011, 9, 13)
    | (2011, 10, 5)
    | (2011, 12, 27) => true
    (2012, 1, 23 | 24 | 25)
    | (2012, 4, 4)
    | (2012, 5, 10)
    | (2012, 10, 1 | 23) => true
    (2013, 2, 11 | 12 | 13)
    | (2013, 4, 4)
    | (2013, 5, 17)
    | (2013, 6, 12)
    | (2013, 9, 20)
    | (2013, 10, 14) => true
    (2014, 1, 31)
    | (2014, 2, 1 | 2 | 3)
    | (2014, 5, 6)
    | (2014, 6, 2)
    | (2014, 9, 9)
    | (2014, 10, 2) => true
    (2015, 2, 19 | 20)
    | (2015, 4, 7)
    | (2015, 5, 25)
    | (2015, 6, 20)
    | (2015, 9, 3 | 28)
    | (2015, 10, 21) => true
    (2016, 2, 8 | 9 | 10)
    | (2016, 4, 4)
    | (2016, 6, 9)
    | (2016, 9, 16)
    | (2016, 10, 10)
    | (2016, 12, 27) => true
    (2017, 1, 30 | 31) | (2017, 4, 4) | (2017, 5, 3 | 30) | (2017, 10, 5) =>
      true
    (2018, 2, 16 | 19)
    | (2018, 4, 5)
    | (2018, 5, 22)
    | (2018, 6, 18)
    | (2018, 9, 25)
    | (2018, 10, 17) => true
    (2019, 2, 5 | 6 | 7) | (2019, 4, 5) | (2019, 6, 7) | (2019, 10, 7) => true
    (2020, 1, 27 | 28)
    | (2020, 4, 4 | 30)
    | (2020, 6, 25)
    | (2020, 10, 2 | 26) => true
    (2021, 2, 12 | 15)
    | (2021, 4, 5)
    | (2021, 5, 19)
    | (2021, 6, 14)
    | (2021, 9, 22)
    | (2021, 10, 14) => true
    (2022, 2, 1 | 2 | 3)
    | (2022, 4, 5)
    | (2022, 5, 9)
    | (2022, 6, 3)
    | (2022, 9, 12)
    | (2022, 10, 4) => true
    (2023, 1, 23 | 24 | 25)
    | (2023, 4, 5)
    | (2023, 5, 26)
    | (2023, 6, 22)
    | (2023, 10, 23) => true
    (2024, 2, 12 | 13)
    | (2024, 4, 4)
    | (2024, 5, 15)
    | (2024, 6, 10)
    | (2024, 9, 18)
    | (2024, 10, 11) => true
    (2025, 1, 29 | 30 | 31)
    | (2025, 4, 4)
    | (2025, 5, 5)
    | (2025, 10, 7 | 29) => true
    (2026, 2, 17 | 18 | 19)
    | (2026, 4, 7)
    | (2026, 5, 25)
    | (2026, 6, 19)
    | (2026, 10, 19) => true
    _ => false
  }
}

///|
pub impl @time.CalendarImpl for HongKong with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for HongKong with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for HongKong with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for HongKong with fn is_business_day(self, date) {
  self.is_business_day(date)
}
