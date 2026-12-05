// Ported from QuantLib v1.44 ql/time/calendars/romania.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/romania.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 StatPro Italia srl
// Copyright (C) 2015 Riccardo Barone
// Copyright (C) 2018 Matthias Lungwitz

///|
#derive(Eq)
pub(all) enum RomaniaMarket {
  Public
  BVB
}

///|
pub struct Romania {
  base : @time.CalendarImplBase
  market : RomaniaMarket
}

///|
let romania_public_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let romania_bvb_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Romania::new(market~ : RomaniaMarket = BVB) -> Romania {
  let base = match market {
    Public => romania_public_base
    BVB => romania_bvb_base
  }
  { base, market, }
}

///|
pub fn Romania::base(self : Romania) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Romania::name(self : Romania) -> String {
  if self.market == RomaniaMarket::Public {
    "Romania"
  } else {
    "Bucharest stock exchange"
  }
}

///|
pub fn Romania::is_weekend(_ : Romania, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Romania::is_business_day(self : Romania, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_orthodox_easter_monday(year)
  let public_holiday = self.is_weekend(weekday) ||
    (day <= 2 && month == 1) ||
    (day == 24 && month == 1) ||
    day_of_year == easter_monday ||
    (day == 1 && month == 5) ||
    day_of_year == easter_monday + 49 ||
    (day == 1 && month == 6 && year >= 2017) ||
    (day == 15 && month == 8) ||
    (day == 30 && month == 11) ||
    (day == 1 && month == 12) ||
    (day >= 25 && day <= 26 && month == 12)
  let bvb_extra = self.market == RomaniaMarket::BVB &&
    year == 2014 &&
    month == 12 &&
    (day == 24 || day == 31)
  !(public_holiday || bvb_extra)
}

///|
fn calendar_orthodox_easter_monday(year : Int32) -> Int32 {
  let a = year % 4
  let b = year % 7
  let c = year % 19
  let d = (19 * c + 15) % 30
  let e = (2 * a + 4 * b - d + 34) % 7
  let month = (d + e + 114) / 31
  let day = (d + e + 114) % 31 + 1
  let gregorian_offset = if year < 2100 { 13 } else { 14 }
  calendar_easter_day_of_year(year, month, day) + gregorian_offset + 1
}

///|
pub impl @time.CalendarImpl for Romania with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Romania with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Romania with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Romania with fn is_business_day(self, date) {
  self.is_business_day(date)
}
