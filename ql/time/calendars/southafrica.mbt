// Ported from QuantLib v1.44 ql/time/calendars/southafrica.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/southafrica.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2023, 2024 Skandinaviska Enskilda Banken AB (publ)

///|
pub struct SouthAfrica {
  base : @time.CalendarImplBase
}

///|
let south_africa_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn SouthAfrica::new() -> SouthAfrica {
  { base: south_africa_shared_base, }
}

///|
pub fn SouthAfrica::base(self : SouthAfrica) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn SouthAfrica::name(_ : SouthAfrica) -> String {
  "South Africa"
}

///|
pub fn SouthAfrica::is_weekend(
  _ : SouthAfrica,
  weekday : @time.Weekday,
) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn SouthAfrica::is_business_day(
  self : SouthAfrica,
  date : @time.Date,
) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let day_of_year = date.day_of_year()
  let easter_monday = calendar_easter_monday(year)
  let observed = day == 1 || (day == 2 && weekday == @time.Monday)
  let holiday = self.is_weekend(weekday) ||
    (observed && month == 1) ||
    day_of_year == easter_monday - 3 ||
    day_of_year == easter_monday ||
    ((day == 21 || (day == 22 && weekday == @time.Monday)) && month == 3) ||
    ((day == 27 || (day == 28 && weekday == @time.Monday)) && month == 4) ||
    (observed && month == 5) ||
    ((day == 16 || (day == 17 && weekday == @time.Monday)) && month == 6) ||
    ((day == 9 || (day == 10 && weekday == @time.Monday)) && month == 8) ||
    ((day == 24 || (day == 25 && weekday == @time.Monday)) && month == 9) ||
    ((day == 16 || (day == 17 && weekday == @time.Monday)) && month == 12) ||
    (day == 25 && month == 12) ||
    ((day == 26 || (day == 27 && weekday == @time.Monday)) && month == 12) ||
    (day == 14 && month == 4 && year == 2004) ||
    (day == 22 && month == 4 && year == 2009) ||
    (day == 3 && month == 8 && year == 2016) ||
    (day == 1 && month == 11 && year == 2021) ||
    (day == 29 && month == 5 && year == 2024) ||
    (day == 4 && month == 11 && year == 2026) ||
    (day == 27 && month == 12 && year == 2022) ||
    (day == 15 && month == 12 && year == 2023)
  !holiday
}

///|
pub impl @time.CalendarImpl for SouthAfrica with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for SouthAfrica with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for SouthAfrica with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for SouthAfrica with fn is_business_day(self, date) {
  self.is_business_day(date)
}
