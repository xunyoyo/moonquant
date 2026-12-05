// Ported from QuantLib v1.44 ql/time/date.cpp.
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
#derive(Eq, Compare, Debug, Hash)
struct Date(Int32)

///|
pub type Day = Int32

///|
pub type Year = Int32

///|
#derive(Eq, Compare, Debug)
pub(all) enum Month {
  January
  February
  March
  April
  May
  June
  July
  August
  September
  October
  November
  December
}

///|
pub let jan : Month = January

///|
pub let feb : Month = February

///|
pub let mar : Month = March

///|
pub let apr : Month = April

///|
pub let jun : Month = June

///|
pub let jul : Month = July

///|
pub let aug : Month = August

///|
pub let sep : Month = September

///|
pub let oct : Month = October

///|
pub let nov : Month = November

///|
pub let dec : Month = December

///|
pub fn Month::to_int(self : Month) -> Int32 {
  match self {
    January => 1
    February => 2
    March => 3
    April => 4
    May => 5
    June => 6
    July => 7
    August => 8
    September => 9
    October => 10
    November => 11
    December => 12
  }
}

///|
pub fn Month::from_int(month : Int32) -> Month raise @base.QlError {
  match month {
    1 => January
    2 => February
    3 => March
    4 => April
    5 => May
    6 => June
    7 => July
    8 => August
    9 => September
    10 => October
    11 => November
    12 => December
    _ => @base.ql_fail("unknown month (\{month})")
  }
}

///|
let month_names : ReadOnlyArray[String] = [
  "January", "February", "March", "April", "May", "June", "July", "August", "September",
  "October", "November", "December",
]

///|
pub impl Show for Month with fn to_string(self) {
  month_names[self.to_int() - 1]
}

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
/// QuantLib treats 1900 as a leap year to match Excel serials.
pub fn Date::is_leap(year : Year) -> Bool raise @base.QlError {
  @base.ql_require(year >= 1900 && year <= 2200, "year outside valid range")
  year == 1900 || is_leap_year(year)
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
fn month_length(year : Int32, month : Int32) -> Int32 {
  month_offset(year, month + 1) - month_offset(year, month)
}

///|
pub impl Default for Date with fn default() {
  Date(0)
}

///|
pub impl @base.QlNull for Date with fn ql_null() {
  Default::default()
}

///|
pub fn Date::new(
  year : Int32,
  month : Int32,
  day : Int32,
) -> Date raise @base.QlError {
  @base.ql_require(year >= 1901 && year <= 2199, "year must be in [1901, 2199]")
  @base.ql_require(month >= 1 && month <= 12, "month must be in [1, 12]")
  let days = month_length(year, month)
  @base.ql_require(day >= 1 && day <= days, "day is outside the month")
  Date(year_offset(year) + month_offset(year, month) + day)
}

///|
pub fn Date::from_month(
  year : Year,
  month : Month,
  day : Day,
) -> Date raise @base.QlError {
  Date::new(year, month.to_int(), day)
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
  if self.0 == 0 {
    return 1899
  }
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
  if self.0 == 0 {
    return (year, 0, 0)
  }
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

///|
pub fn Date::calendar_month(self : Date) -> Month raise @base.QlError {
  Month::from_int(self.month())
}

///|
/// Returns the one-based day of the year, or zero for the null date.
pub fn Date::day_of_year(self : Date) -> Day {
  if self.0 == 0 {
    0
  } else {
    self.0 - year_offset(self.year())
  }
}

///|
pub fn Date::weekday(self : Date) -> Weekday {
  match self.0 % 7 {
    1 => Sunday
    2 => Monday
    3 => Tuesday
    4 => Wednesday
    5 => Thursday
    6 => Friday
    _ => Saturday
  }
}

///|
pub fn Date::min_date() -> Date {
  Date(first_serial)
}

///|
pub fn Date::max_date() -> Date {
  Date(last_serial)
}

///|
pub fn Date::start_of_month(self : Date) -> Date raise @base.QlError {
  let (year, month, _) = self.year_month_day()
  Date::new(year, month, 1)
}

///|
pub fn Date::is_start_of_month(self : Date) -> Bool {
  self.day() == 1
}

///|
pub fn Date::end_of_month(self : Date) -> Date raise @base.QlError {
  @base.ql_require(self.0 != 0, "null date has no month")
  let (year, month, _) = self.year_month_day()
  Date(year_offset(year) + month_offset(year, month + 1))
}

///|
pub fn Date::is_end_of_month(self : Date) -> Bool {
  let (year, month, day) = self.year_month_day()
  month != 0 && day == month_length(year, month)
}

///|
pub fn Date::next_weekday(
  self : Date,
  weekday : Weekday,
) -> Date raise @base.QlError {
  let delta = weekday.to_int() - self.weekday().to_int()
  self.add_days((delta + 7) % 7)
}

///|
pub fn Date::nth_weekday(
  nth : Int32,
  weekday : Weekday,
  month : Month,
  year : Year,
) -> Date raise @base.QlError {
  @base.ql_require(
    nth > 0,
    "zeroth day of week in a given (month, year) is undefined",
  )
  @base.ql_require(nth < 6, "no more than 5 weekday in a given (month, year)")
  let first = Date::from_month(year, month, 1).weekday().to_int()
  let offset = (weekday.to_int() - first + 7) % 7
  Date::from_month(year, month, 1 + offset + 7 * (nth - 1))
}

///|
fn Date::advance(
  self : Date,
  length : Int64,
  unit : TimeUnit,
) -> Date raise @base.QlError {
  match unit {
    Days => from_wide_serial(self.0.to_int64() + length)
    Weeks => from_wide_serial(self.0.to_int64() + 7L * length)
    Months | Years => {
      @base.ql_require(self.0 != 0, "null date has no month")
      let (year, month, day) = self.year_month_day()
      let shift = if unit == Years { length * 12L } else { length }
      let absolute_month = year.to_int64() * 12L +
        (month - 1).to_int64() +
        shift
      // Check the year before converting to the date's Int32 components.
      // The constructor handles year 1900 just as in QuantLib.
      @base.ql_ensure(
        absolute_month >= 1900L * 12L && absolute_month < 2200L * 12L,
        "year out of bounds. It must be in [1901,2199]",
      )
      let new_year = (absolute_month / 12L).to_int()
      let new_month = (absolute_month % 12L).to_int() + 1
      let new_day = day.min(month_length(new_year, new_month))
      Date::new(new_year, new_month, new_day)
    }
    _ => @base.ql_fail("undefined time units")
  }
}

///|
pub fn Date::add_period(
  self : Date,
  period : Period,
) -> Date raise @base.QlError {
  self.advance(period.length().to_int64(), period.units())
}

///|
pub fn Date::sub_period(
  self : Date,
  period : Period,
) -> Date raise @base.QlError {
  self.advance(-period.length().to_int64(), period.units())
}

///|
/// Returns the signed difference from the first date to the second.
pub fn days_between(first : Date, second : Date) -> @base.Time {
  second.days_since(first).to_double()
}

///|
pub fn hash_value(date : Date) -> Int32 {
  date.serial_number()
}

///|
fn date_from_unix_millis(millis : Int64) -> Date raise @base.QlError {
  let days = millis / 86400000L
  let days = if millis % 86400000L < 0L { days - 1L } else { days }
  from_wide_serial(25569L + days)
}

///|
/// D0045: The system clock is converted to a UTC date.
pub fn Date::todays_date() -> Date raise @base.QlError {
  date_from_unix_millis(@env.now().reinterpret_as_int64())
}

///|
pub(all) struct ShortDateHolder {
  d : Date
}

///|
pub(all) struct LongDateHolder {
  d : Date
}

///|
pub(all) struct IsoDateHolder {
  d : Date
}

///|
pub(all) struct FormattedDateHolder {
  d : Date
  f : String
}

///|
pub fn short_date(d : Date) -> ShortDateHolder {
  { d, }
}

///|
pub fn long_date(d : Date) -> LongDateHolder {
  { d, }
}

///|
pub fn iso_date(d : Date) -> IsoDateHolder {
  { d, }
}

///|
/// Formats a date with strftime directives in the classic C locale.
pub fn formatted_date(d : Date, f : String) -> FormattedDateHolder {
  { d, f, }
}

///|
fn pad_date_number(number : Int32, width : Int32, pad~ : Char = '0') -> String {
  number.to_string().pad_start(width, pad)
}

///|
pub impl Show for ShortDateHolder with fn to_string(self) {
  if self.d.0 == 0 {
    return "null date"
  }
  let (year, month, day) = self.d.year_month_day()
  "\{pad_date_number(month, 2)}/\{pad_date_number(day, 2)}/\{year}"
}

///|
pub impl Show for LongDateHolder with fn to_string(self) {
  if self.d.0 == 0 {
    return "null date"
  }
  let (year, month, day) = self.d.year_month_day()
  "\{month_names[month - 1]} \{Show::to_string(@base.ordinal(day))}, \{year}"
}

///|
pub impl Show for IsoDateHolder with fn to_string(self) {
  if self.d.0 == 0 {
    return "null date"
  }
  let (year, month, day) = self.d.year_month_day()
  "\{year}-\{pad_date_number(month, 2)}-\{pad_date_number(day, 2)}"
}

///|
pub impl Show for Date with fn to_string(self) {
  Show::to_string(long_date(self))
}

///|
fn iso_week(
  year : Year,
  day_index : Int32,
  monday_index : Int32,
) -> (Year, Int32) {
  // Each ISO week belongs to the year containing its Thursday.
  let thursday = day_index + 3 - monday_index
  let year_length = if is_leap_year(year) { 366 } else { 365 }
  if thursday < 0 {
    let previous_length = if is_leap_year(year - 1) { 366 } else { 365 }
    (year - 1, (thursday + previous_length) / 7 + 1)
  } else if thursday >= year_length {
    (year + 1, 1)
  } else {
    (year, thursday / 7 + 1)
  }
}

///|
fn format_date_directive(date : Date, directive : Char) -> String? {
  let (year, month, day) = date.year_month_day()
  let weekday = date.weekday()
  let month_name = month_names[month - 1]
  let day_index = date.day_of_year() - 1
  let sunday_index = weekday.to_int() - 1
  let monday_index = (sunday_index + 6) % 7
  let rendered = match directive {
    'a' => Show::to_string(short_weekday(weekday))
    'A' => Show::to_string(weekday)
    'b' | 'h' => month_name[0:3].to_owned()
    'B' => month_name
    'c' =>
      "\{Show::to_string(short_weekday(weekday))} \{month_name[0:3]} \{pad_date_number(day, 2, pad=' ')} 00:00:00 \{year}"
    'C' => pad_date_number(year / 100, 2)
    'd' => pad_date_number(day, 2)
    'D' | 'x' =>
      "\{pad_date_number(month, 2)}/\{pad_date_number(day, 2)}/\{pad_date_number(year % 100, 2)}"
    'e' => pad_date_number(day, 2, pad=' ')
    'F' => Show::to_string(iso_date(date))
    'g' | 'G' | 'V' => {
      let (week_year, week) = iso_week(year, day_index, monday_index)
      match directive {
        'g' => pad_date_number(week_year % 100, 2)
        'G' => week_year.to_string()
        _ => pad_date_number(week, 2)
      }
    }
    'H' | 'M' | 'S' => "00"
    'I' => "12"
    'j' => pad_date_number(day_index + 1, 3)
    'm' => pad_date_number(month, 2)
    'n' => "\n"
    'p' => "AM"
    'r' => "12:00:00 AM"
    'R' => "00:00"
    't' => "\t"
    'T' | 'X' => "00:00:00"
    'u' => (monday_index + 1).to_string()
    // The first Sunday or Monday starts week one. Earlier days are week zero.
    'U' => pad_date_number((day_index + 7 - sunday_index) / 7, 2)
    'W' => pad_date_number((day_index + 7 - monday_index) / 7, 2)
    'w' => sunday_index.to_string()
    'y' => pad_date_number(year % 100, 2)
    'Y' => year.to_string()
    'z' | 'Z' => ""
    '%' => "%"
    _ => return None
  }
  Some(rendered)
}

///|
pub impl Show for FormattedDateHolder with fn to_string(self) {
  if self.d.0 == 0 {
    return "null date"
  }
  let output = StringBuilder()
  let mut pending = None
  for char in self.f {
    if char.to_int() == 0 {
      break
    }
    match pending {
      None =>
        if char == '%' {
          pending = Some('%')
        } else {
          output.write_char(char)
        }
      Some('%') if char == 'E' || char == 'O' => pending = Some(char)
      Some(prefix) => {
        // Classic-locale era and alternate-digit directives use ordinary digits.
        match format_date_directive(self.d, char) {
          Some(rendered) => output.write_string(rendered)
          None => {
            output.write_char('%')
            if prefix != '%' {
              output.write_char(prefix)
            }
            output.write_char(char)
          }
        }
        pending = None
      }
    }
  }
  if pending is Some(prefix) {
    output.write_char('%')
    if prefix != '%' {
      output.write_char(prefix)
    }
  }
  output.to_string()
}
