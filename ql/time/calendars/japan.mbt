// Ported from QuantLib v1.44 ql/time/calendars/japan.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/japan.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2000-2003 RiskMap srl
// Copyright (C) 2003 Kawanishi Tomoya
// Copyright (C) 2016, 2019, 2020 Eisuke Tani

///|
pub struct Japan {
  base : @time.CalendarImplBase
}

///|
let japan_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Japan::new() -> Japan {
  { base: japan_base, }
}

///|
pub fn Japan::base(self : Japan) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Japan::name(_ : Japan) -> String {
  "Japan"
}

///|
pub fn Japan::is_weekend(_ : Japan, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn Japan::is_business_day(self : Japan, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let monday = weekday == @time.Monday
  let years_since_2000 = year - 2000
  let moving_amount = years_since_2000.to_double() * 0.242194
  // The divisions and final conversions truncate toward zero as in C++.
  let leap_years = years_since_2000 / 4 +
    years_since_2000 / 100 -
    years_since_2000 / 400
  let vernal_equinox = (20.69115 + moving_amount - leap_years.to_double()).to_int()
  let autumnal_equinox = (23.09 + moving_amount - leap_years.to_double()).to_int()
  !(self.is_weekend(weekday) ||
  // New Year's Day and bank holidays
  (day >= 1 && day <= 3 && month == 1) ||
  // Coming of Age Day
  (monday && day >= 8 && day <= 14 && month == 1 && year >= 2000) ||
  ((day == 15 || (day == 16 && monday)) && month == 1 && year < 2000) ||
  // National Foundation Day
  ((day == 11 || (day == 12 && monday)) && month == 2) ||
  // Emperors' birthdays
  ((day == 23 || (day == 24 && monday)) && month == 2 && year >= 2020) ||
  (
    (day == 23 || (day == 24 && monday)) &&
    month == 12 &&
    year >= 1989 &&
    year < 2019
  ) ||
  (
    (day == vernal_equinox || (day == vernal_equinox + 1 && monday)) &&
    month == 3
  ) ||
  // Greenery Day
  ((day == 29 || (day == 30 && monday)) && month == 4) ||
  // Constitution Memorial Day, Holiday for a Nation, and Children's Day
  (day >= 3 && day <= 5 && month == 5) ||
  (
    day == 6 &&
    month == 5 &&
    (monday || weekday == @time.Tuesday || weekday == @time.Wednesday)
  ) ||
  (
  // Marine Day
    monday &&
    day >= 15 &&
    day <= 21 &&
    month == 7 &&
    ((year >= 2003 && year < 2020) || year >= 2022)
  ) ||
  (
    (day == 20 || (day == 21 && monday)) &&
    month == 7 &&
    year >= 1996 &&
    year < 2003
  ) ||
  (day == 23 && month == 7 && year == 2020) ||
  (day == 22 && month == 7 && year == 2021) ||
  // Mountain Day
  (
    (day == 11 || (day == 12 && monday)) &&
    month == 8 &&
    ((year >= 2016 && year < 2020) || year >= 2022)
  ) ||
  (day == 10 && month == 8 && year == 2020) ||
  (day == 9 && month == 8 && year == 2021) ||
  // Respect for the Aged Day
  (monday && day >= 15 && day <= 21 && month == 9 && year >= 2003) ||
  ((day == 15 || (day == 16 && monday)) && month == 9 && year < 2003) ||
  // A single day between Respect for the Aged Day and the Autumnal Equinox
  (
    weekday == @time.Tuesday &&
    day + 1 == autumnal_equinox &&
    day >= 16 &&
    day <= 22 &&
    month == 9 &&
    year >= 2003
  ) ||
  (
    (day == autumnal_equinox || (day == autumnal_equinox + 1 && monday)) &&
    month == 9
  ) ||
  // Health and Sports Day
  (
    monday &&
    day >= 8 &&
    day <= 14 &&
    month == 10 &&
    ((year >= 2000 && year < 2020) || year >= 2022)
  ) ||
  ((day == 10 || (day == 11 && monday)) && month == 10 && year < 2000) ||
  (day == 24 && month == 7 && year == 2020) ||
  (day == 23 && month == 7 && year == 2021) ||
  // National Culture Day and Labor Thanksgiving Day
  ((day == 3 || (day == 4 && monday)) && month == 11) ||
  ((day == 23 || (day == 24 && monday)) && month == 11) ||
  (day == 31 && month == 12) ||
  // One-off imperial events and special holidays
  (day == 10 && month == 4 && year == 1959) ||
  (day == 24 && month == 2 && year == 1989) ||
  (day == 12 && month == 11 && year == 1990) ||
  (day == 9 && month == 6 && year == 1993) ||
  (day == 30 && month == 4 && year == 2019) ||
  ((day == 1 || day == 2) && month == 5 && year == 2019) ||
  (day == 22 && month == 10 && year == 2019))
}

///|
pub impl @time.CalendarImpl for Japan with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Japan with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Japan with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Japan with fn is_business_day(self, date) {
  self.is_business_day(date)
}
