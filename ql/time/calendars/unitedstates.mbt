// Ported from QuantLib v1.44 ql/time/calendars/unitedstates.hpp.
// Ported from QuantLib v1.44 ql/time/calendars/unitedstates.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2017 Peter Caspers
// Copyright (C) 2017 Oleg Kulkov
// Copyright (C) 2023 Skandinaviska Enskilda Banken AB (publ)
// Copyright (C) 2024 Dirk Eddelbuettel

///|
pub(all) enum UnitedStatesMarket {
  Settlement
  NYSE
  GovernmentBond
  NERC
  LiborImpact
  FederalReserve
  SOFR
}

///|
pub struct UnitedStates {
  base : @time.CalendarImplBase
  market : UnitedStatesMarket
}

///|
let us_settlement_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let us_libor_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let us_nyse_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let us_government_bond_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let us_nerc_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let us_federal_reserve_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
let us_sofr_shared_base : @time.CalendarImplBase = @time.CalendarImplBase::new()

///|
pub fn UnitedStates::new(
  market~ : UnitedStatesMarket = UnitedStatesMarket::Settlement,
) -> UnitedStates {
  let base = match market {
    UnitedStatesMarket::Settlement => us_settlement_shared_base
    UnitedStatesMarket::LiborImpact => us_libor_shared_base
    UnitedStatesMarket::NYSE => us_nyse_shared_base
    UnitedStatesMarket::GovernmentBond => us_government_bond_shared_base
    UnitedStatesMarket::NERC => us_nerc_shared_base
    UnitedStatesMarket::FederalReserve => us_federal_reserve_shared_base
    UnitedStatesMarket::SOFR => us_sofr_shared_base
  }
  { base, market, }
}

///|
pub fn UnitedStates::base(self : UnitedStates) -> @time.CalendarImplBase {
  self.base
}

///|
pub fn UnitedStates::name(self : UnitedStates) -> String {
  match self.market {
    UnitedStatesMarket::Settlement => "US settlement"
    UnitedStatesMarket::NYSE => "New York stock exchange"
    UnitedStatesMarket::GovernmentBond => "US government bond market"
    UnitedStatesMarket::NERC => "North American Energy Reliability Council"
    UnitedStatesMarket::LiborImpact => "US with Libor impact"
    UnitedStatesMarket::FederalReserve => "Federal Reserve Bankwire System"
    UnitedStatesMarket::SOFR => "SOFR fixing calendar"
  }
}

///|
pub fn UnitedStates::is_weekend(
  _ : UnitedStates,
  weekday : @time.Weekday,
) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
pub fn UnitedStates::is_business_day(
  self : UnitedStates,
  date : @time.Date,
) -> Bool {
  let weekday = date.weekday()
  let day = date.day()
  let day_of_year = date.day_of_year()
  let month = date.month()
  let year = date.year()
  let easter_monday = us_easter_monday(year)
  match self.market {
    UnitedStatesMarket::Settlement =>
      !us_settlement_holiday(day, month, year, weekday)
    UnitedStatesMarket::LiborImpact => {
      let july_observed = month == 7 &&
        year >= 2015 &&
        (
          (day == 5 && weekday == @time.Monday) ||
          (day == 3 && weekday == @time.Friday)
        )
      july_observed || !us_settlement_holiday(day, month, year, weekday)
    }
    UnitedStatesMarket::NYSE =>
      !us_nyse_holiday(day, day_of_year, month, year, weekday, easter_monday)
    UnitedStatesMarket::GovernmentBond =>
      !us_government_bond_holiday(
        day, day_of_year, month, year, weekday, easter_monday,
      )
    UnitedStatesMarket::SOFR =>
      day_of_year != easter_monday - 3 &&
      !us_government_bond_holiday(
        day, day_of_year, month, year, weekday, easter_monday,
      )
    UnitedStatesMarket::NERC => !us_nerc_holiday(day, month, year, weekday)
    UnitedStatesMarket::FederalReserve =>
      !us_federal_reserve_holiday(day, month, year, weekday)
  }
}

///|
fn us_is_weekend(weekday : @time.Weekday) -> Bool {
  weekday == @time.Saturday || weekday == @time.Sunday
}

///|
fn us_washington_birthday(
  day : Int32,
  month : Int32,
  year : Int32,
  weekday : @time.Weekday,
) -> Bool {
  if year >= 1971 {
    day >= 15 && day <= 21 && weekday == @time.Monday && month == 2
  } else {
    (
      day == 22 ||
      (day == 23 && weekday == @time.Monday) ||
      (day == 21 && weekday == @time.Friday)
    ) &&
    month == 2
  }
}

///|
fn us_memorial_day(
  day : Int32,
  month : Int32,
  year : Int32,
  weekday : @time.Weekday,
) -> Bool {
  if year >= 1971 {
    day >= 25 && weekday == @time.Monday && month == 5
  } else {
    (
      day == 30 ||
      (day == 31 && weekday == @time.Monday) ||
      (day == 29 && weekday == @time.Friday)
    ) &&
    month == 5
  }
}

///|
fn us_labor_day(day : Int32, month : Int32, weekday : @time.Weekday) -> Bool {
  day <= 7 && weekday == @time.Monday && month == 9
}

///|
fn us_columbus_day(
  day : Int32,
  month : Int32,
  year : Int32,
  weekday : @time.Weekday,
) -> Bool {
  day >= 8 &&
  day <= 14 &&
  weekday == @time.Monday &&
  month == 10 &&
  year >= 1971
}

///|
fn us_veterans_day(
  day : Int32,
  month : Int32,
  year : Int32,
  weekday : @time.Weekday,
) -> Bool {
  if year <= 1970 || year >= 1978 {
    (
      day == 11 ||
      (day == 12 && weekday == @time.Monday) ||
      (day == 10 && weekday == @time.Friday)
    ) &&
    month == 11
  } else {
    day >= 22 && day <= 28 && weekday == @time.Monday && month == 10
  }
}

///|
fn us_veterans_day_no_saturday(
  day : Int32,
  month : Int32,
  year : Int32,
  weekday : @time.Weekday,
) -> Bool {
  if year <= 1970 || year >= 1978 {
    (day == 11 || (day == 12 && weekday == @time.Monday)) && month == 11
  } else {
    day >= 22 && day <= 28 && weekday == @time.Monday && month == 10
  }
}

///|
fn us_juneteenth(
  day : Int32,
  month : Int32,
  year : Int32,
  weekday : @time.Weekday,
  move_to_friday~ : Bool = true,
) -> Bool {
  (
    day == 19 ||
    (day == 20 && weekday == @time.Monday) ||
    (day == 18 && weekday == @time.Friday && move_to_friday)
  ) &&
  month == 6 &&
  year >= 2022
}

///|
fn us_new_year_holiday(
  day : Int32,
  month : Int32,
  weekday : @time.Weekday,
) -> Bool {
  ((day == 1 || (day == 2 && weekday == @time.Monday)) && month == 1) ||
  (day == 31 && weekday == @time.Friday && month == 12)
}

///|
fn us_independence_day_holiday(
  day : Int32,
  month : Int32,
  weekday : @time.Weekday,
) -> Bool {
  (
    day == 4 ||
    (day == 5 && weekday == @time.Monday) ||
    (day == 3 && weekday == @time.Friday)
  ) &&
  month == 7
}

///|
fn us_christmas_holiday(
  day : Int32,
  month : Int32,
  weekday : @time.Weekday,
) -> Bool {
  (
    day == 25 ||
    (day == 26 && weekday == @time.Monday) ||
    (day == 24 && weekday == @time.Friday)
  ) &&
  month == 12
}

///|
fn us_thanksgiving(day : Int32, month : Int32, weekday : @time.Weekday) -> Bool {
  day >= 22 && day <= 28 && weekday == @time.Thursday && month == 11
}

///|
fn us_settlement_holiday(
  day : Int32,
  month : Int32,
  year : Int32,
  weekday : @time.Weekday,
) -> Bool {
  us_is_weekend(weekday) ||
  us_new_year_holiday(day, month, weekday) ||
  (
    day >= 15 &&
    day <= 21 &&
    weekday == @time.Monday &&
    month == 1 &&
    year >= 1983
  ) ||
  us_washington_birthday(day, month, year, weekday) ||
  us_memorial_day(day, month, year, weekday) ||
  us_juneteenth(day, month, year, weekday) ||
  us_independence_day_holiday(day, month, weekday) ||
  us_labor_day(day, month, weekday) ||
  us_columbus_day(day, month, year, weekday) ||
  us_veterans_day(day, month, year, weekday) ||
  us_thanksgiving(day, month, weekday) ||
  us_christmas_holiday(day, month, weekday)
}

///|
fn us_nyse_holiday(
  day : Int32,
  day_of_year : Int32,
  month : Int32,
  year : Int32,
  weekday : @time.Weekday,
  easter_monday : Int32,
) -> Bool {
  us_is_weekend(weekday) ||
  ((day == 1 || (day == 2 && weekday == @time.Monday)) && month == 1) ||
  us_washington_birthday(day, month, year, weekday) ||
  day_of_year == easter_monday - 3 ||
  us_memorial_day(day, month, year, weekday) ||
  us_juneteenth(day, month, year, weekday) ||
  us_independence_day_holiday(day, month, weekday) ||
  us_labor_day(day, month, weekday) ||
  us_thanksgiving(day, month, weekday) ||
  us_christmas_holiday(day, month, weekday) ||
  (
    year >= 1998 &&
    day >= 15 &&
    day <= 21 &&
    weekday == @time.Monday &&
    month == 1
  ) ||
  (
    (year <= 1968 || (year <= 1980 && year % 4 == 0)) &&
    month == 11 &&
    day <= 7 &&
    weekday == @time.Tuesday
  ) ||
  (year == 2025 && month == 1 && day == 9) ||
  (year == 2018 && month == 12 && day == 5) ||
  (year == 2012 && month == 10 && (day == 29 || day == 30)) ||
  (year == 2007 && month == 1 && day == 2) ||
  (year == 2004 && month == 6 && day == 11) ||
  (year == 2001 && month == 9 && day >= 11 && day <= 14) ||
  (year == 1994 && month == 4 && day == 27) ||
  (year == 1985 && month == 9 && day == 27) ||
  (year == 1977 && month == 7 && day == 14) ||
  (year == 1973 && month == 1 && day == 25) ||
  (year == 1972 && month == 12 && day == 28) ||
  (year == 1969 && month == 7 && day == 21) ||
  (year == 1969 && month == 3 && day == 31) ||
  (year == 1969 && month == 2 && day == 10) ||
  (year == 1968 && month == 7 && day == 5) ||
  (year == 1968 && day_of_year >= 163 && weekday == @time.Wednesday) ||
  (year == 1968 && month == 4 && day == 9) ||
  (year == 1963 && month == 11 && day == 25) ||
  (year == 1961 && month == 5 && day == 29) ||
  (year == 1958 && month == 12 && day == 26) ||
  ((year == 1954 || year == 1956 || year == 1965) && month == 12 && day == 24)
}

///|
fn us_good_friday(day_of_year : Int32, easter_monday : Int32) -> Bool {
  day_of_year == easter_monday - 3
}

///|
fn us_government_bond_holiday(
  day : Int32,
  day_of_year : Int32,
  month : Int32,
  year : Int32,
  weekday : @time.Weekday,
  easter_monday : Int32,
) -> Bool {
  us_is_weekend(weekday) ||
  ((day == 1 || (day == 2 && weekday == @time.Monday)) && month == 1) ||
  (
    day >= 15 &&
    day <= 21 &&
    weekday == @time.Monday &&
    month == 1 &&
    year >= 1983
  ) ||
  us_washington_birthday(day, month, year, weekday) ||
  (us_good_friday(day_of_year, easter_monday) && (year < 1996 || day > 7)) ||
  us_memorial_day(day, month, year, weekday) ||
  us_juneteenth(day, month, year, weekday) ||
  us_independence_day_holiday(day, month, weekday) ||
  us_labor_day(day, month, weekday) ||
  us_columbus_day(day, month, year, weekday) ||
  us_veterans_day_no_saturday(day, month, year, weekday) ||
  us_thanksgiving(day, month, weekday) ||
  us_christmas_holiday(day, month, weekday) ||
  (year == 2018 && month == 12 && day == 5) ||
  (year == 2012 && month == 10 && day == 30) ||
  (year == 2004 && month == 6 && day == 11)
}

///|
fn us_nerc_holiday(
  day : Int32,
  month : Int32,
  year : Int32,
  weekday : @time.Weekday,
) -> Bool {
  us_is_weekend(weekday) ||
  ((day == 1 || (day == 2 && weekday == @time.Monday)) && month == 1) ||
  us_memorial_day(day, month, year, weekday) ||
  ((day == 4 || (day == 5 && weekday == @time.Monday)) && month == 7) ||
  us_labor_day(day, month, weekday) ||
  us_thanksgiving(day, month, weekday) ||
  ((day == 25 || (day == 26 && weekday == @time.Monday)) && month == 12)
}

///|
fn us_federal_reserve_holiday(
  day : Int32,
  month : Int32,
  year : Int32,
  weekday : @time.Weekday,
) -> Bool {
  us_is_weekend(weekday) ||
  ((day == 1 || (day == 2 && weekday == @time.Monday)) && month == 1) ||
  (
    day >= 15 &&
    day <= 21 &&
    weekday == @time.Monday &&
    month == 1 &&
    year >= 1983
  ) ||
  us_washington_birthday(day, month, year, weekday) ||
  us_memorial_day(day, month, year, weekday) ||
  us_juneteenth(day, month, year, weekday, move_to_friday=false) ||
  ((day == 4 || (day == 5 && weekday == @time.Monday)) && month == 7) ||
  us_labor_day(day, month, weekday) ||
  us_columbus_day(day, month, year, weekday) ||
  us_veterans_day_no_saturday(day, month, year, weekday) ||
  us_thanksgiving(day, month, weekday) ||
  ((day == 25 || (day == 26 && weekday == @time.Monday)) && month == 12)
}

///|
fn us_easter_monday(year : Int32) -> Int32 {
  let a = year % 19
  let b = year / 100
  let c = year % 100
  let d = b / 4
  let e = b % 4
  let f = (b + 8) / 25
  let g = (b - f + 1) / 3
  let h = (19 * a + b - d - g + 15) % 30
  let i = c / 4
  let k = c % 4
  let l = (32 + 2 * e + 2 * i - h - k) % 7
  let m = (a + 11 * h + 22 * l) / 451
  let month = (h + l - 7 * m + 114) / 31
  let day = (h + l - 7 * m + 114) % 31 + 1
  let days_before_month = if month == 3 { 59 } else { 90 }
  let leap_year = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
  days_before_month + day + (if month > 2 && leap_year { 1 } else { 0 }) + 1
}

///|
pub impl @time.CalendarImpl for UnitedStates with fn base(self) {
  self.base()
}

///|
pub impl @time.CalendarImpl for UnitedStates with fn name(self) {
  self.name()
}

///|
pub impl @time.CalendarImpl for UnitedStates with fn is_weekend(self, weekday) {
  self.is_weekend(weekday)
}

///|
pub impl @time.CalendarImpl for UnitedStates with fn is_business_day(self, date) {
  self.is_business_day(date)
}
