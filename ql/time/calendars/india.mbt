// Ported from QuantLib v1.44 ql/time/calendars/india.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/india.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2007, 2008, 2009, 2010, 2011 StatPro Italia srl
// Copyright (C) 2023, 2024 Skandinaviska Enskilda Banken AB (publ)

///|
/// National Stock Exchange of India holiday calendar.
#derive(Eq)
pub(all) enum IndiaMarket {
  NSE
}

///|
pub struct India {
  base : @time.CalendarImplBase
}

///|
let india_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// All India instances use the same implementation and holiday overrides.
/// The market enum admits the sole market supported by C++ (K0036).
pub fn India::new(market~ : IndiaMarket = NSE) -> India {
  ignore(market)
  { base: india_shared_base, }
}

///|
pub fn India::base(self : India) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn India::name(_ : India) -> String {
  "National Stock Exchange of India"
}

///|
pub fn India::is_weekend(_ : India, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
let india_special_holidays : Array[(Int32, Int32, Int32)] = [
  (2005, 1, 21),
  (2005, 9, 7),
  (2005, 10, 12),
  (2005, 11, 1),
  (2005, 11, 3),
  (2005, 11, 15),
  (2006, 1, 11),
  (2006, 2, 9),
  (2006, 3, 15),
  (2006, 4, 6),
  (2006, 4, 11),
  (2006, 5, 1),
  (2006, 10, 24),
  (2006, 10, 25),
  (2007, 1, 1),
  (2007, 1, 30),
  (2007, 2, 16),
  (2007, 3, 27),
  (2007, 5, 1),
  (2007, 5, 2),
  (2007, 11, 9),
  (2007, 12, 21),
  (2008, 3, 6),
  (2008, 3, 20),
  (2008, 4, 18),
  (2008, 5, 1),
  (2008, 5, 19),
  (2008, 9, 3),
  (2008, 10, 2),
  (2008, 10, 9),
  (2008, 10, 28),
  (2008, 10, 30),
  (2008, 11, 13),
  (2008, 12, 9),
  (2009, 1, 8),
  (2009, 2, 23),
  (2009, 3, 10),
  (2009, 3, 11),
  (2009, 4, 3),
  (2009, 4, 7),
  (2009, 5, 1),
  (2009, 9, 21),
  (2009, 9, 28),
  (2009, 10, 19),
  (2009, 11, 2),
  (2009, 12, 28),
  (2010, 1, 1),
  (2010, 2, 12),
  (2010, 3, 1),
  (2010, 3, 24),
  (2010, 9, 10),
  (2010, 11, 5),
  (2010, 11, 17),
  (2010, 12, 17),
  (2011, 3, 2),
  (2011, 4, 12),
  (2011, 8, 31),
  (2011, 9, 1),
  (2011, 10, 6),
  (2011, 10, 26),
  (2011, 10, 27),
  (2011, 11, 7),
  (2011, 11, 10),
  (2011, 12, 6),
  (2012, 2, 20),
  (2012, 3, 8),
  (2012, 4, 5),
  (2012, 8, 20),
  (2012, 9, 19),
  (2012, 10, 24),
  (2012, 11, 14),
  (2012, 11, 28),
  (2013, 3, 27),
  (2013, 4, 19),
  (2013, 4, 24),
  (2013, 8, 9),
  (2013, 9, 9),
  (2013, 10, 16),
  (2013, 11, 4),
  (2013, 11, 14),
  (2014, 2, 27),
  (2014, 3, 17),
  (2014, 4, 8),
  (2014, 7, 29),
  (2014, 8, 29),
  (2014, 10, 3),
  (2014, 10, 6),
  (2014, 10, 24),
  (2014, 11, 4),
  (2014, 11, 6),
  (2019, 2, 19),
  (2019, 3, 4),
  (2019, 3, 21),
  (2019, 4, 1),
  (2019, 4, 17),
  (2019, 4, 29),
  (2019, 6, 5),
  (2019, 8, 12),
  (2019, 9, 2),
  (2019, 9, 10),
  (2019, 10, 8),
  (2019, 10, 21),
  (2019, 10, 28),
  (2019, 11, 12),
  (2020, 2, 19),
  (2020, 2, 21),
  (2020, 3, 10),
  (2020, 3, 25),
  (2020, 4, 1),
  (2020, 4, 2),
  (2020, 4, 6),
  (2020, 5, 7),
  (2020, 5, 25),
  (2020, 10, 30),
  (2020, 11, 16),
  (2020, 11, 30),
  (2021, 2, 19),
  (2021, 3, 11),
  (2021, 3, 29),
  (2021, 4, 13),
  (2021, 4, 14),
  (2021, 4, 21),
  (2021, 5, 26),
  (2021, 7, 21),
  (2021, 9, 10),
  (2021, 10, 15),
  (2021, 10, 19),
  (2021, 11, 5),
  (2021, 11, 19),
  (2022, 3, 1),
  (2022, 3, 18),
  (2022, 5, 3),
  (2022, 5, 16),
  (2022, 8, 31),
  (2022, 10, 5),
  (2022, 10, 26),
  (2022, 11, 8),
  (2023, 3, 7),
  (2023, 3, 22),
  (2023, 3, 30),
  (2023, 4, 4),
  (2023, 5, 5),
  (2023, 6, 29),
  (2023, 8, 16),
  (2023, 9, 19),
  (2023, 9, 29),
  (2023, 10, 24),
  (2023, 11, 14),
  (2023, 11, 27),
  (2024, 1, 22),
  (2024, 2, 19),
  (2024, 3, 8),
  (2024, 3, 25),
  (2024, 4, 1),
  (2024, 4, 9),
  (2024, 4, 11),
  (2024, 4, 17),
  (2024, 4, 21),
  (2024, 5, 20),
  (2024, 5, 23),
  (2024, 6, 17),
  (2024, 7, 17),
  (2024, 9, 16),
  (2024, 11, 1),
  (2024, 11, 15),
  (2025, 2, 19),
  (2025, 2, 26),
  (2025, 3, 14),
  (2025, 3, 31),
  (2025, 4, 10),
  (2025, 5, 12),
  (2025, 9, 5),
  (2025, 10, 22),
  (2025, 11, 5),
  (2026, 1, 15),
  (2026, 2, 19),
  (2026, 3, 3),
  (2026, 3, 19),
  (2026, 3, 26),
  (2026, 3, 31),
  (2026, 4, 1),
  (2026, 5, 28),
  (2026, 6, 26),
  (2026, 8, 26),
  (2026, 9, 14),
  (2026, 10, 20),
  (2026, 11, 10),
  (2026, 11, 24),
]

///|
pub fn India::is_business_day(
  self : India,
  date : @time.Date,
) -> Bool raise @base.QlError {
  let weekday = date.weekday()
  let (year, month, day) = date.year_month_day()
  let day_of_year = date.day_of_year()
  // C++ computes Easter Monday before evaluating the weekend and fixed-date rules.
  let easter_monday = @time.WesternImpl::easter_monday(year)
  if self.is_weekend(weekday) ||
    (day == 26 && month == 1) ||
    day_of_year == easter_monday - 3 ||
    (day == 14 && month == 4) ||
    (day == 1 && month == 5) ||
    (day == 15 && month == 8) ||
    (day == 2 && month == 10) ||
    (day == 25 && month == 12) {
    return false
  }
  for (holiday_year, holiday_month, holiday_day) in india_special_holidays {
    if holiday_year == year && holiday_month == month && holiday_day == day {
      return false
    }
  }
  true
}

///|
pub impl @time.CalendarImpl for India with fn base(self) {
  self.base
}

///|
pub impl @time.CalendarImpl for India with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for India with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for India with fn is_business_day(self, date) {
  self.is_business_day(date)
}
