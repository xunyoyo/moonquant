// Ported from QuantLib v1.44 ql/utilities/dataparsers.hpp.
// Ported from QuantLib v1.44 ql/utilities/dataparsers.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Decillion Pty(Ltd)
// Copyright (C) 2006 Joseph Wang
// Copyright (C) 2009 Mark Joshi
// Copyright (C) 2009 StatPro Italia srl
// Copyright (2) 2009 Mark Joshi
// Copyright (2) 2009 StatPro Italia srl

///|
pub struct PeriodParser {}

///|
pub struct DateParser {}

///|
pub fn PeriodParser::parse(str : String) -> @time.Period raise @base.QlError {
  @base.ql_require(str.length() > 1, "period string length must be at least 2")
  let units = str.to_array()
  let mut result : @time.Period? = None
  let mut chunk_start = 0
  for index = 0; index < units.length(); index = index + 1 {
    let unit = units[index]
    if is_period_unit(unit) {
      let chunk = str[chunk_start:index + 1].to_owned()
      let period = parse_one_period(chunk)
      result = match result {
        None => Some(period)
        Some(previous) => Some(previous.add_checked(period))
      }
      chunk_start = index + 1
    }
  }
  if chunk_start < str.length() {
    @base.ql_fail("unknown '\\{str}' unit")
  }
  match result {
    Some(period) => period
    None => @base.ql_fail("unknown '\\{str}' unit")
  }
}

///|
fn is_period_unit(char : Char) -> Bool {
  char == 'D' ||
  char == 'd' ||
  char == 'W' ||
  char == 'w' ||
  char == 'M' ||
  char == 'm' ||
  char == 'Y' ||
  char == 'y'
}

///|
fn parse_one_period(str : String) -> @time.Period raise @base.QlError {
  @base.ql_require(
    str.length() > 1,
    "single period require a string of at least 2 characters",
  )
  let chars = str.to_array()
  let unit_index = chars.length() - 1
  let unit = chars[unit_index]
  let units = match unit {
    'D' | 'd' => @time.Days
    'W' | 'w' => @time.Weeks
    'M' | 'm' => @time.Months
    'Y' | 'y' => @time.Years
    _ => @base.ql_fail("unknown '\{str[unit_index:chars.length()]}' unit")
  }
  let mut number_start = chars.length()
  for index = 0; index < unit_index; index = index + 1 {
    let char = chars[index]
    if number_start == chars.length() &&
      (is_ascii_digit(char) || char == '-' || char == '+') {
      number_start = index
    }
  }
  @base.ql_require(number_start < unit_index, "no numbers of \{units} provided")
  let number_text = str[number_start:unit_index].to_owned()
  let length = parse_stoi_prefix(
    number_text,
    "unable to parse the number of units of \{units} in '\{str}'",
  )
  @time.Period::new(length, units)
}

///|
fn is_ascii_digit(char : Char) -> Bool {
  char >= '0' && char <= '9'
}

///|
fn parse_stoi_prefix(
  str : String,
  context : String,
) -> Int32 raise @base.QlError {
  let chars = str.to_array()
  let mut index = 0
  while index < chars.length() && is_space(chars[index]) {
    index = index + 1
  }
  let mut sign = 1
  if index < chars.length() && (chars[index] == '-' || chars[index] == '+') {
    sign = if chars[index] == '-' { -1 } else { 1 }
    index = index + 1
  }
  let mut digits = 0
  let mut value : Int64 = 0L
  while index < chars.length() && is_ascii_digit(chars[index]) {
    value = value * 10L + (chars[index].to_int() - '0'.to_int()).to_int64()
    digits = digits + 1
    index = index + 1
  }
  @base.ql_require(digits > 0, "\{context}. Error: invalid integer")
  if sign < 0 {
    value = -value
  }
  @base.ql_require(
    value >= -2147483648L && value <= 2147483647L,
    "\{context}. Error: integer out of range",
  )
  value.to_int()
}

///|
fn is_space(char : Char) -> Bool {
  char == ' ' ||
  char == '\t' ||
  char == '\n' ||
  char == '\r' ||
  char.to_int() == 11 ||
  char.to_int() == 12
}

///|
pub fn DateParser::parseISO(str : String) -> @time.Date raise @base.QlError {
  let chars = str.to_array()
  @base.ql_require(
    chars.length() == 10 && chars[4] == '-' && chars[7] == '-',
    "invalid format",
  )
  let year = parse_stoi_prefix(str[0:4].to_owned(), "invalid year")
  let month = parse_stoi_prefix(str[5:7].to_owned(), "invalid month")
  let day = parse_stoi_prefix(str[8:10].to_owned(), "invalid day")
  @time.Date::new(year, month, day)
}

///|
pub fn DateParser::parseFormatted(
  str : String,
  fmt : String,
) -> @time.Date raise @base.QlError {
  let input = str.to_array()
  let format = fmt.to_array()
  let mut input_index = 0
  let mut format_index = 0
  let mut year : Int32? = None
  let mut month : Int32? = None
  let mut day : Int32? = None
  let mut ordinal : Int32? = None
  let mut weekday : Int32? = None
  let mut century : Int32? = None
  let mut iso_year : Int32? = None
  let mut iso_week : Int32? = None
  let mut calendar_week : Int32? = None
  let mut calendar_week_start : Int32? = None
  while format_index < format.length() {
    let format_char = format[format_index]
    if format_char == '%' {
      format_index = format_index + 1
      @base.ql_require(format_index < format.length(), "invalid date format")
      if format[format_index] == 'E' || format[format_index] == 'O' {
        format_index = format_index + 1
        @base.ql_require(format_index < format.length(), "invalid date format")
      }
      let directive = format[format_index]
      match directive {
        'Y' => {
          let value = formatted_number(input, input_index, 4, 4)
          input_index = value.1
          year = Some(value.0)
        }
        'y' => {
          let value = formatted_number(input, input_index, 2, 2)
          input_index = value.1
          year = Some(2000 + value.0)
        }
        'C' => {
          let value = formatted_number(input, input_index, 2, 2)
          input_index = value.1
          century = Some(value.0)
        }
        'm' => {
          let value = formatted_number(input, input_index, 1, 2)
          input_index = value.1
          month = Some(value.0)
        }
        'd' | 'e' => {
          while input_index < input.length() && input[input_index] == ' ' {
            input_index = input_index + 1
          }
          let value = formatted_number(input, input_index, 1, 2)
          input_index = value.1
          day = Some(value.0)
        }
        'j' => {
          let value = formatted_number(input, input_index, 1, 3)
          input_index = value.1
          ordinal = Some(value.0)
        }
        'G' => {
          let value = formatted_number(input, input_index, 4, 4)
          input_index = value.1
          iso_year = Some(value.0)
        }
        'g' => {
          let value = formatted_number(input, input_index, 2, 2)
          input_index = value.1
          iso_year = Some(
            if value.0 <= 68 {
              2000 + value.0
            } else {
              1900 + value.0
            },
          )
        }
        'V' => {
          let value = formatted_number(input, input_index, 2, 2)
          input_index = value.1
          iso_week = Some(value.0)
        }
        'u' => {
          let value = formatted_number(input, input_index, 1, 1)
          input_index = value.1
          @base.ql_require(
            value.0 >= 1 && value.0 <= 7,
            "weekday is outside [1, 7]",
          )
          weekday = Some(value.0 % 7 + 1)
        }
        'w' => {
          let value = formatted_number(input, input_index, 1, 1)
          input_index = value.1
          @base.ql_require(
            value.0 >= 0 && value.0 <= 6,
            "weekday is outside [0, 6]",
          )
          weekday = Some(value.0 + 1)
        }
        'U' | 'W' => {
          let value = formatted_number(input, input_index, 2, 2)
          input_index = value.1
          calendar_week = Some(value.0)
          calendar_week_start = Some(if directive == 'U' { 0 } else { 1 })
        }
        'b' | 'h' | 'B' => {
          let value = formatted_month(input, input_index, directive == 'B')
          input_index = value.1
          month = Some(value.0)
        }
        'a' | 'A' => {
          let value = formatted_weekday(input, input_index, directive == 'A')
          input_index = value.1
          weekday = Some(value.0)
        }
        'F' => {
          let y = formatted_number(input, input_index, 4, 4)
          input_index = y.1
          expect_formatted_char(input, input_index, '-')
          input_index = input_index + 1
          let m = formatted_number(input, input_index, 1, 2)
          input_index = m.1
          expect_formatted_char(input, input_index, '-')
          input_index = input_index + 1
          let d = formatted_number(input, input_index, 1, 2)
          input_index = d.1
          year = Some(y.0)
          month = Some(m.0)
          day = Some(d.0)
        }
        'D' | 'x' => {
          let m = formatted_number(input, input_index, 1, 2)
          input_index = m.1
          expect_formatted_char(input, input_index, '/')
          input_index = input_index + 1
          let d = formatted_number(input, input_index, 1, 2)
          input_index = d.1
          expect_formatted_char(input, input_index, '/')
          input_index = input_index + 1
          let y = formatted_number(input, input_index, 2, 2)
          input_index = y.1
          month = Some(m.0)
          day = Some(d.0)
          year = Some(2000 + y.0)
        }
        'H' | 'I' | 'M' | 'S' => {
          let value = formatted_number(input, input_index, 2, 2)
          input_index = value.1
        }
        'p' => {
          let value = formatted_word(input, input_index)
          @base.ql_require(
            ascii_equal_ignore_case(value.0, "AM") ||
            ascii_equal_ignore_case(value.0, "PM"),
            "invalid meridiem marker",
          )
          input_index = value.1
        }
        'R' => input_index = parse_formatted_time(input, input_index, false)
        'T' | 'X' =>
          input_index = parse_formatted_time(input, input_index, true)
        'r' => {
          input_index = parse_formatted_time(input, input_index, true)
          while input_index < input.length() && is_space(input[input_index]) {
            input_index = input_index + 1
          }
          let value = formatted_word(input, input_index)
          @base.ql_require(
            ascii_equal_ignore_case(value.0, "AM") ||
            ascii_equal_ignore_case(value.0, "PM"),
            "invalid meridiem marker",
          )
          input_index = value.1
        }
        'c' => {
          let w = formatted_weekday(input, input_index, false)
          weekday = Some(w.0)
          input_index = w.1
          expect_formatted_char(input, input_index, ' ')
          input_index = input_index + 1
          let m = formatted_month(input, input_index, false)
          month = Some(m.0)
          input_index = m.1
          expect_formatted_char(input, input_index, ' ')
          input_index = input_index + 1
          while input_index < input.length() && input[input_index] == ' ' {
            input_index = input_index + 1
          }
          let d = formatted_number(input, input_index, 1, 2)
          day = Some(d.0)
          input_index = parse_formatted_time(input, d.1, true)
          while input_index < input.length() && is_space(input[input_index]) {
            input_index = input_index + 1
          }
          let y = formatted_number(input, input_index, 4, 4)
          year = Some(y.0)
          input_index = y.1
        }
        'n' | 't' =>
          if directive == 'n' {
            expect_formatted_char(input, input_index, '\n')
            input_index = input_index + 1
          } else {
            expect_formatted_char(input, input_index, '\t')
            input_index = input_index + 1
          }
        'z' | 'Z' => {
          let value = formatted_zone(input, input_index)
          input_index = value
        }
        '%' => {
          expect_formatted_char(input, input_index, '%')
          input_index = input_index + 1
        }
        _ => @base.ql_fail("unsupported date format directive %\{directive}")
      }
      format_index = format_index + 1
    } else {
      if is_space(format_char) {
        while input_index < input.length() && is_space(input[input_index]) {
          input_index = input_index + 1
        }
      } else {
        expect_formatted_char(input, input_index, format_char)
        input_index = input_index + 1
      }
      format_index = format_index + 1
    }
  }
  let y = match year {
    Some(value) =>
      match century {
        Some(prefix) => prefix * 100 + value % 100
        None => value
      }
    None =>
      match iso_year {
        Some(value) => value
        None => @base.ql_fail("date format must include year")
      }
  }
  let date = match (month, day, ordinal, iso_year, iso_week, calendar_week) {
    (Some(m), Some(d), _, _, _, _) => @time.Date::new(y, m, d)
    (_, _, Some(value), _, _, _) => {
      let year_start = @time.Date::new(y, 1, 1)
      let max_day = if @time.Date::is_leap(y) { 366 } else { 365 }
      @base.ql_require(
        value >= 1 && value <= max_day,
        "day of year is outside the year",
      )
      year_start.add_days(value - 1)
    }
    (_, _, _, Some(week_year), Some(week), _) => {
      let week_day = match weekday {
        Some(value) => value
        None => @base.ql_fail("ISO week date requires a weekday")
      }
      @base.ql_require(week >= 1 && week <= 53, "ISO week is outside [1, 53]")
      let january_fourth = @time.Date::new(week_year, 1, 4)
      let monday_offset = (january_fourth.weekday().to_int() + 5) % 7
      let result = january_fourth.add_days(
        (week - 1) * 7 + week_day - 2 - monday_offset,
      )
      let thursday = result.add_days(3 - (result.weekday().to_int() + 5) % 7)
      @base.ql_require(
        thursday.year() == week_year,
        "ISO week is outside the year",
      )
      result
    }
    (_, _, _, _, _, Some(week)) => {
      let week_day = match weekday {
        Some(value) => value - 1
        None => @base.ql_fail("calendar week date requires a weekday")
      }
      let week_start = match calendar_week_start {
        Some(value) => value
        None => 0
      }
      @base.ql_require(
        week >= 0 && week <= 53,
        "calendar week is outside [0, 53]",
      )
      let january_first = @time.Date::new(y, 1, 1)
      let january_weekday = if week_start == 0 {
        january_first.weekday().to_int() - 1
      } else {
        (january_first.weekday().to_int() + 5) % 7
      }
      let formatted_weekday = if week_start == 0 {
        week_day
      } else {
        (week_day + 6) % 7
      }
      let day_offset = if week == 0 {
        formatted_weekday - january_weekday
      } else {
        (7 - january_weekday) % 7 + (week - 1) * 7 + formatted_weekday
      }
      @base.ql_require(
        day_offset >= 0,
        "weekday does not belong to calendar week",
      )
      let result = january_first.add_days(day_offset)
      @base.ql_require(result.year() == y, "calendar week is outside the year")
      result
    }
    _ => {
      let m = match month {
        Some(value) => value
        None => 1
      }
      let d = match day {
        Some(value) => value
        None => 1
      }
      @time.Date::new(y, m, d)
    }
  }
  match weekday {
    Some(value) =>
      @base.ql_require(
        date.weekday().to_int() == value,
        "weekday does not match date",
      )
    None => ()
  }
  date
}

///|
fn formatted_number(
  input : Array[Char],
  start : Int32,
  minimum_width : Int32,
  maximum_width : Int32,
) -> (Int32, Int32) raise @base.QlError {
  let mut end = start
  while end < input.length() &&
        is_ascii_digit(input[end]) &&
        end - start < maximum_width {
    end = end + 1
  }
  @base.ql_require(end - start >= minimum_width, "date does not match format")
  let mut value = 0
  for index in start..<end {
    value = value * 10 + input[index].to_int() - '0'.to_int()
  }
  (value, end)
}

///|
fn formatted_word(
  input : Array[Char],
  start : Int32,
) -> (String, Int32) raise @base.QlError {
  let mut end = start
  while end < input.length() && is_ascii_letter(input[end]) {
    end = end + 1
  }
  @base.ql_require(end > start, "date does not match format")
  (chars_to_string(input, start, end), end)
}

///|
fn parse_formatted_time(
  input : Array[Char],
  start : Int32,
  with_seconds : Bool,
) -> Int32 raise @base.QlError {
  let hour = formatted_number(input, start, 2, 2)
  @base.ql_require(hour.0 <= 23, "hour is outside [0, 23]")
  expect_formatted_char(input, hour.1, ':')
  let minute = formatted_number(input, hour.1 + 1, 2, 2)
  @base.ql_require(minute.0 <= 59, "minute is outside [0, 59]")
  if with_seconds {
    expect_formatted_char(input, minute.1, ':')
    let second = formatted_number(input, minute.1 + 1, 2, 2)
    @base.ql_require(second.0 <= 60, "second is outside [0, 60]")
    second.1
  } else {
    minute.1
  }
}

///|
fn formatted_zone(input : Array[Char], start : Int32) -> Int32 {
  let mut end = start
  while end < input.length() &&
        (
          is_ascii_letter(input[end]) ||
          is_ascii_digit(input[end]) ||
          input[end] == '+' ||
          input[end] == '-' ||
          input[end] == ':'
        ) {
    end = end + 1
  }
  end
}

///|
fn expect_formatted_char(
  input : Array[Char],
  index : Int32,
  expected : Char,
) -> Unit raise @base.QlError {
  @base.ql_require(
    index < input.length() && input[index] == expected,
    "date does not match format",
  )
}

///|
fn formatted_month(
  input : Array[Char],
  start : Int32,
  full_name : Bool,
) -> (Int32, Int32) raise @base.QlError {
  let names : ReadOnlyArray[String] = [
    "January", "February", "March", "April", "May", "June", "July", "August", "September",
    "October", "November", "December",
  ]
  let mut end = start
  while end < input.length() && is_ascii_letter(input[end]) {
    end = end + 1
  }
  let token = chars_to_string(input, start, end)
  let mut result : Int32? = None
  for index = 0; index < names.length(); index = index + 1 {
    let expected = if full_name {
      names[index]
    } else {
      names[index][0:3].to_owned()
    }
    if ascii_equal_ignore_case(token, expected) {
      result = Some(index + 1)
    }
  }
  match result {
    Some(month) => (month, end)
    None => @base.ql_fail("invalid month name")
  }
}

///|
fn formatted_weekday(
  input : Array[Char],
  start : Int32,
  full_name : Bool,
) -> (Int32, Int32) raise @base.QlError {
  let names : ReadOnlyArray[String] = [
    "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday",
  ]
  let mut end = start
  while end < input.length() && is_ascii_letter(input[end]) {
    end = end + 1
  }
  let token = chars_to_string(input, start, end)
  let mut result : Int32? = None
  for index = 0; index < names.length(); index = index + 1 {
    let expected = if full_name {
      names[index]
    } else {
      names[index][0:3].to_owned()
    }
    if ascii_equal_ignore_case(token, expected) {
      result = Some(index + 1)
    }
  }
  match result {
    Some(weekday) => (weekday, end)
    None => @base.ql_fail("invalid weekday name")
  }
}

///|
fn is_ascii_letter(char : Char) -> Bool {
  (char >= 'A' && char <= 'Z') || (char >= 'a' && char <= 'z')
}

///|
fn chars_to_string(chars : Array[Char], start : Int32, end : Int32) -> String {
  let output = StringBuilder()
  for index in start..<end {
    output.write_char(chars[index])
  }
  output.to_string()
}

///|
fn ascii_equal_ignore_case(left : String, right : String) -> Bool {
  let left_chars = left.to_array()
  let right_chars = right.to_array()
  if left_chars.length() != right_chars.length() {
    return false
  }
  for index = 0; index < left_chars.length(); index = index + 1 {
    if ascii_lower(left_chars[index]) != ascii_lower(right_chars[index]) {
      return false
    }
  }
  true
}

///|
fn ascii_lower(char : Char) -> Char {
  if char >= 'A' && char <= 'Z' {
    (char.to_int() + 'a'.to_int() - 'A'.to_int()).unsafe_to_char()
  } else {
    char
  }
}
