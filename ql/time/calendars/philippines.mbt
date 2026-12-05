// Ported from QuantLib v1.44 ql/time/calendars/philippines.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/philippines.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Lawrenz Law

///|
#derive(Eq)
pub(all) enum PhilippinesMarket {
  PSE
}

///|
pub struct Philippines {
  base : @time.CalendarImplBase
  market : PhilippinesMarket
}

///|
let philippines_pse_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// The market enum excludes unknown markets at compile time (K0036).
pub fn Philippines::new(market~ : PhilippinesMarket = PSE) -> Philippines {
  { base: philippines_pse_shared_base, market, }
}

///|
pub fn Philippines::base(self : Philippines) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn Philippines::name(_ : Philippines) -> String {
  "Philippine stock exchange"
}

///|
pub fn Philippines::is_weekend(
  _ : Philippines,
  weekday : @time.Weekday,
) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
fn is_philippine_special_day(year : Int32, month : Int32, day : Int32) -> Bool {
  match (year, month, day) {
    (2020, 1, 25)
    | (2020, 2, 25)
    | (2020, 3, 17)
    | (2020, 3, 18)
    | (2020, 5, 25)
    | (2020, 7, 31)
    | (2020, 11, 2)
    | (2020, 11, 12)
    | (2020, 12, 24) => true
    (2021, 2, 12) | (2021, 2, 25) | (2021, 5, 13) | (2021, 7, 20) => true
    (2022, 2, 1)
    | (2022, 2, 25)
    | (2022, 5, 3)
    | (2022, 5, 9)
    | (2022, 7, 10)
    | (2022, 9, 26)
    | (2022, 10, 31)
    | (2022, 12, 26) => true
    (2023, 1, 2)
    | (2023, 2, 24)
    | (2023, 4, 10)
    | (2023, 4, 21)
    | (2023, 6, 28)
    | (2023, 10, 30)
    | (2023, 11, 2)
    | (2023, 11, 27)
    | (2023, 12, 26) => true
    (2024, 2, 9)
    | (2024, 2, 10)
    | (2024, 4, 10)
    | (2024, 6, 17)
    | (2024, 7, 24)
    | (2024, 8, 23)
    | (2024, 11, 2)
    | (2024, 12, 24) => true
    (2025, 1, 29)
    | (2025, 4, 1)
    | (2025, 5, 12)
    | (2025, 6, 6)
    | (2025, 7, 27)
    | (2025, 10, 31)
    | (2025, 12, 24) => true
    (2026, 2, 17)
    | (2026, 3, 20)
    | (2026, 5, 27)
    | (2026, 11, 2)
    | (2026, 12, 24) => true
    (2027, 2, 6) | (2027, 3, 10) | (2027, 5, 17) => true
    _ => false
  }
}

///|
pub fn Philippines::is_business_day(
  self : Philippines,
  date : @time.Date,
) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let em = calendar_easter_monday(year)
  let dd = date.day_of_year()
  if self.is_weekend(weekday) {
    return false
  }
  if (year == 2021 && month == 12 && day == 31) ||
    (year == 2023 && month == 11 && day == 30) ||
    (year == 2024 && month == 8 && day == 21) {
    return true
  }
  let fixed = (day == 1 && month == 1) ||
    dd == em - 4 ||
    dd == em - 3 ||
    (day == 9 && month == 4) ||
    (day == 1 && month == 5) ||
    (day == 12 && month == 6) ||
    (day == 21 && month == 8 && year >= 2004) ||
    (day >= 25 && month == 8 && weekday == @time.Monday) ||
    (day == 1 && month == 11) ||
    (day == 30 && month == 11) ||
    (day == 8 && month == 12 && year >= 2018) ||
    (day == 25 && month == 12) ||
    (day == 30 && month == 12) ||
    (day == 31 && month == 12)
  !(fixed || is_philippine_special_day(year, month, day))
}

///|
pub impl @time.CalendarImpl for Philippines with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for Philippines with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for Philippines with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for Philippines with fn is_business_day(self, date) {
  self.is_business_day(date)
}
