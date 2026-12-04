// Ported from QuantLib v1.44 `ql/time/date.cpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl
// Copyright (C) 2004, 2005, 2006 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2006 Toyin Akin
// Copyright (C) 2015 Klaus Spanderen
// Copyright (C) 2020 Leonardo Arcari
// Copyright (C) 2020 Kline s.r.l.

///|
#derive(Eq, Compare, Debug)
struct Date(Int32)

///|
let first_serial = 367

///|
let last_serial = 109574

///|
let month_offsets : ReadOnlyArray[Int32] = [
  0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334, 365,
]

///|
fn is_leap_year(year : Int32) -> Bool {
  year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
}

///|
fn leap_days_through(year : Int32) -> Int32 {
  year / 4 - year / 100 + year / 400
}

// Excel serials include the fictitious leap day in 1900.

///|
fn year_offset(year : Int32) -> Int32 {
  366 +
  (year - 1901) * 365 +
  leap_days_through(year - 1) -
  leap_days_through(1900)
}

///|
fn month_offset(year : Int32, month : Int32) -> Int32 {
  month_offsets[month - 1] +
  (if month > 2 && is_leap_year(year) { 1 } else { 0 })
}

///|
pub fn Date::new(
  year : Int32,
  month : Int32,
  day : Int32,
) -> Date raise @base.QlError {
  @base.ql_require(year >= 1901 && year <= 2199, "year must be in [1901, 2199]")
  @base.ql_require(month >= 1 && month <= 12, "month must be in [1, 12]")
  let offset = month_offset(year, month)
  let days = month_offset(year, month + 1) - offset
  @base.ql_require(day >= 1 && day <= days, "day is outside the month")
  Date(year_offset(year) + offset + day)
}

///|
fn from_wide_serial(serial : Int64) -> Date raise @base.QlError {
  @base.ql_require(
    serial >= first_serial.to_int64() && serial <= last_serial.to_int64(),
    "date serial is outside the supported range",
  )
  Date(serial.to_int())
}

///|
pub fn Date::from_serial(serial : Int32) -> Date raise @base.QlError {
  from_wide_serial(serial.to_int64())
}

///|
pub fn Date::serial_number(self : Date) -> Int32 {
  self.0
}

///|
pub fn Date::add_days(self : Date, days : Int32) -> Date raise @base.QlError {
  from_wide_serial(self.0.to_int64() + days.to_int64())
}

///|
pub fn Date::sub_days(self : Date, days : Int32) -> Date raise @base.QlError {
  from_wide_serial(self.0.to_int64() - days.to_int64())
}

///|
pub fn Date::days_since(self : Date, earlier : Date) -> Int32 {
  self.0 - earlier.0
}

///|
pub fn Date::year(self : Date) -> Int32 {
  let year = 1901 + (self.0 - first_serial) / 365
  if self.0 <= year_offset(year) {
    year - 1
  } else {
    year
  }
}

///|
pub fn Date::year_month_day(self : Date) -> (Int32, Int32, Int32) {
  let year = self.year()
  let day_of_year = self.0 - year_offset(year)
  let mut month = 1
  while month < 12 && day_of_year > month_offset(year, month + 1) {
    month += 1
  }
  (year, month, day_of_year - month_offset(year, month))
}

///|
pub fn Date::month(self : Date) -> Int32 {
  let (_, month, _) = self.year_month_day()
  month
}

///|
pub fn Date::day(self : Date) -> Int32 {
  let (_, _, day) = self.year_month_day()
  day
}
