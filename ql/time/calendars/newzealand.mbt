// Ported from QuantLib v1.44 ql/time/calendars/newzealand.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/newzealand.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 StatPro Italia srl
// Copyright (C) 2011, 2012, 2013, 2014, 2017, 2022, 2023, 2024 Skandinaviska Enskilda Banken AB (publ)

///|
#derive(Eq)
pub(all) enum NewZealandMarket {
  Wellington
  Auckland
}

///|
pub struct NewZealand {
  base : @time.CalendarImplBase
  market : NewZealandMarket
}

///|
let new_zealand_wellington_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let new_zealand_auckland_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
/// The market enum excludes unknown markets at compile time (K0036).
pub fn NewZealand::new(market~ : NewZealandMarket = Wellington) -> NewZealand {
  let base = match market {
    Wellington => new_zealand_wellington_shared_base
    Auckland => new_zealand_auckland_shared_base
  }
  { base, market, }
}

///|
pub fn NewZealand::base(self : NewZealand) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn NewZealand::name(self : NewZealand) -> String {
  match self.market {
    Wellington => "New Zealand (Wellington)"
    Auckland => "New Zealand (Auckland)"
  }
}

///|
pub fn NewZealand::is_weekend(_ : NewZealand, weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn NewZealand::is_business_day(
  self : NewZealand,
  date : @time.Date,
) -> Bool {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let em = calendar_easter_monday(year)
  let dd = date.day_of_year()
  let common = self.is_weekend(weekday) ||
    (
      (
        day == 1 ||
        (day == 3 && (weekday == @time.Monday || weekday == @time.Tuesday))
      ) &&
      month == 1
    ) ||
    (
      (
        day == 2 ||
        (day == 4 && (weekday == @time.Monday || weekday == @time.Tuesday))
      ) &&
      month == 1
    ) ||
    (day == 6 && month == 2) ||
    (
      (day == 7 || day == 8) &&
      weekday == @time.Monday &&
      month == 2 &&
      year > 2013
    ) ||
    dd == em - 3 ||
    dd == em ||
    (day == 25 && month == 4) ||
    (
      (day == 26 || day == 27) &&
      weekday == @time.Monday &&
      month == 4 &&
      year > 2013
    ) ||
    (day <= 7 && weekday == @time.Monday && month == 6) ||
    (day >= 22 && day <= 28 && weekday == @time.Monday && month == 10) ||
    (
      (
        day == 25 ||
        (
          (day == 27 || day == 28) &&
          (weekday == @time.Monday || weekday == @time.Tuesday)
        )
      ) &&
      month == 12
    ) ||
    (
      (
        day == 26 ||
        (day == 28 && (weekday == @time.Monday || weekday == @time.Tuesday))
      ) &&
      month == 12
    ) ||
    (day == 20 && month == 6 && year == 2025) ||
    (day == 21 && month == 6 && (year == 2030 || year == 2052)) ||
    (day == 24 && month == 6 && (year == 2022 || year == 2033 || year == 2044)) ||
    (day == 25 && month == 6 && (year == 2027 || year == 2038 || year == 2049)) ||
    (day == 28 && month == 6 && year == 2024) ||
    (day == 29 && month == 6 && (year == 2035 || year == 2046)) ||
    (day == 30 && month == 6 && year == 2051) ||
    (day == 2 && month == 7 && year == 2032) ||
    (day == 3 && month == 7 && (year == 2043 || year == 2048)) ||
    (day == 6 && month == 7 && (year == 2029 || year == 2040)) ||
    (day == 7 && month == 7 && (year == 2034 || year == 2045)) ||
    (day == 10 && month == 7 && (year == 2026 || year == 2037)) ||
    (day == 11 && month == 7 && (year == 2031 || year == 2042)) ||
    (day == 14 && month == 7 && (year == 2023 || year == 2028)) ||
    (day == 15 && month == 7 && (year == 2039 || year == 2050)) ||
    (day == 18 && month == 7 && year == 2036) ||
    (day == 19 && month == 7 && (year == 2041 || year == 2047)) ||
    (day == 26 && month == 9 && year == 2022)
  let anniversary = match self.market {
    Wellington =>
      day >= 19 && day <= 25 && weekday == @time.Monday && month == 1
    Auckland =>
      (day >= 26 && weekday == @time.Monday && month == 1) ||
      (day == 1 && weekday == @time.Monday && month == 2)
  }
  !(common || anniversary)
}

///|
pub impl @time.CalendarImpl for NewZealand with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for NewZealand with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for NewZealand with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for NewZealand with fn is_business_day(self, date) {
  self.is_business_day(date)
}
