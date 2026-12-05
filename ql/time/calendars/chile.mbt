// Ported from QuantLib v1.44 ql/time/calendars/chile.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/chile.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 Anubhav Pandey

///|
#derive(Eq)
pub(all) enum ChileMarket {
  SSE
}

///|
pub struct Chile {
  base : @time.CalendarImplBase
}

///|
let chile_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn Chile::new(market~ : ChileMarket = SSE) -> Chile {
  match market {
    SSE => { base: chile_base, }
  }
}

///|
pub fn Chile::base(self : Chile) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Chile::name(_ : Chile) -> String {
  "Santiago Stock Exchange"
}

///|
pub fn Chile::is_weekend(_ : Chile, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
// Day of the June solstice, except in 2021 when the holiday was the next day.
let chile_aboriginal_people_days : FixedArray[Int32] = [
  21, 21, 21, 20, 20, 21, 21, 20, 20, // 2021-2029
   21, 21, 20, 20, 21, 21, 20, 20, 21, 21, // 2030-2039
   20, 20, 21, 21, 20, 20, 21, 21, 20, 20, // 2040-2049
   20, 21, 20, 20, 20, 21, 20, 20, 20, 21, // 2050-2059
   20, 20, 20, 21, 20, 20, 20, 21, 20, 20, // 2060-2069
   20, 21, 20, 20, 20, 21, 20, 20, 20, 20, // 2070-2079
   20, 20, 20, 20, 20, 20, 20, 20, 20, 20, // 2080-2089
   20, 20, 20, 20, 20, 20, 20, 20, 20, 20, // 2090-2099
   21, 21, 21, 21, 21, 21, 21, 21, 20, 21, // 2100-2109
   21, 21, 20, 21, 21, 21, 20, 21, 21, 21, // 2110-2119
   20, 21, 21, 21, 20, 21, 21, 21, 20, 21, // 2120-2129
   21, 21, 20, 21, 21, 21, 20, 20, 21, 21, // 2130-2139
   20, 20, 21, 21, 20, 20, 21, 21, 20, 20, // 2140-2149
   21, 21, 20, 20, 21, 21, 20, 20, 21, 21, // 2150-2159
   20, 20, 21, 21, 20, 20, 21, 21, 20, 20, // 2160-2169
   20, 21, 20, 20, 20, 21, 20, 20, 20, 21, // 2170-2179
   20, 20, 20, 21, 20, 20, 20, 21, 20, 20, // 2180-2189
   20, 21, 20, 20, 20, 21, 20, 20, 20, 20, // 2190-2199
]

///|
pub fn Chile::is_business_day(self : Chile, date : @time.Date) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  let monday = weekday == @time.Monday
  let friday = weekday == @time.Friday
  !(self.is_weekend(weekday) ||
  (day == 1 && month == 1) ||
  (day == 2 && month == 1 && monday && year > 2016) ||
  // Papal visit
  (day == 16 && month == 1 && year == 2018) ||
  day_of_year == easter_monday - 3 ||
  day_of_year == easter_monday - 2 ||
  // Census Day
  (day == 19 && month == 4 && year == 2017) ||
  ((day == 1 || day == 21) && month == 5) ||
  (
    month == 6 &&
    year >= 2021 &&
    day == chile_aboriginal_people_days[year - 2021]
  ) ||
  // St. Peter and St. Paul
  (day >= 26 && day <= 29 && month == 6 && monday) ||
  (day == 2 && month == 7 && monday) ||
  (day == 16 && month == 7) ||
  (day == 15 && month == 8) ||
  // Independence Day and Army Day
  (day == 16 && month == 9 && year == 2022) ||
  (
    day == 17 &&
    month == 9 &&
    ((monday && year >= 2007) || (friday && year > 2016))
  ) ||
  ((day == 18 || day == 19) && month == 9) ||
  (day == 20 && month == 9 && friday && year >= 2007) ||
  // Discovery of Two Worlds
  (day >= 9 && day <= 12 && month == 10 && monday) ||
  (day == 15 && month == 10 && monday) ||
  // Reformation Day
  (
    (
      (day == 27 && month == 10 && friday) ||
      (
        day == 31 &&
        month == 10 &&
        weekday != @time.Tuesday &&
        weekday != @time.Wednesday
      ) ||
      (day == 2 && month == 11 && friday)
    ) &&
    year >= 2008
  ) ||
  (day == 1 && month == 11) ||
  ((day == 8 || day == 25 || day == 31) && month == 12))
}

///|
pub impl @time.CalendarImpl for Chile with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Chile with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Chile with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Chile with fn is_business_day(self, date) {
  self.is_business_day(date)
}
