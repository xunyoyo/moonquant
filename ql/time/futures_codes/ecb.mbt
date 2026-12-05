// Ported from QuantLib v1.44 ql/time/ecb.hpp.
// Ported from QuantLib v1.44 ql/time/ecb.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009, 2011 Ferdinando Ametrano
// Copyright (C) 2015 Paolo Mazzocchi

///|
/// European Central Bank reserve maintenance dates.
pub struct ECB {}

///|
let ecb_known_serials : @sorted_set.SortedSet[Int32] = @sorted_set.SortedSet([
  38371, 38391, 38420, 38455, 38483, 38511, 38546, 38574, 38602, 38637, 38665, 38692,
  38735, 38756, 38784, 38819, 38847, 38883, 38910, 38938, 38966, 39001, 39029, 39064,
  39099, 39127, 39155, 39190, 39217, 39246, 39274, 39302, 39337, 39365, 39400, 39428,
  39463, 39491, 39519, 39554, 39582, 39610, 39638, 39673, 39701, 39729, 39764, 39792,
  39834, 39855, 39883, 39911, 39946, 39974, 40002, 40037, 40065, 40100, 40128, 40155,
  40198, 40219, 40247, 40282, 40310, 40345, 40373, 40401, 40429, 40464, 40492, 40520,
  40562, 40583, 40611, 40646, 40674, 40709, 40737, 40765, 40800, 40828, 40856, 40891,
  40926, 40954, 40982, 41010, 41038, 41073, 41101, 41129, 41164, 41192, 41227, 41255,
  41290, 41318, 41346, 41374, 41402, 41437, 41465, 41493, 41528, 41556, 41591, 41619,
  41654, 41682, 41710, 41738, 41773, 41801, 41829, 41864, 41892, 41920, 41955, 41983,
  42032, 42074, 42116, 42165, 42207, 42256, 42305, 42347, 42396, 42445, 42487, 42529,
  42578, 42627, 42669, 42718, 42760, 42809, 42858, 42900, 42942, 42991, 43040, 43089,
  43131, 43167, 43216, 43265, 43307, 43356, 43398, 43447, 43495, 43537, 43572, 43628,
  43677, 43726, 43768, 43817, 43859, 43908, 43957, 43992, 44034, 44090, 44139, 44181,
  44223, 44272, 44314, 44363, 44405, 44454, 44503, 44552, 44601, 44636, 44671, 44727,
  44769, 44818, 44867, 44916, 44965, 45007, 45056, 45098, 45140, 45189, 45231, 45280,
  45322, 45364, 45399, 45455, 45497, 45553, 45588, 45644,
])

///|
/// Returns the sorted maintenance date set.
pub fn ECB::known_dates() -> @sorted_set.SortedSet[@time.Date] raise @base.QlError {
  let dates : @sorted_set.SortedSet[@time.Date] = @sorted_set.SortedSet([])
  for serial in ecb_known_serials {
    dates.insert(@time.Date::from_serial(serial))
  }
  dates
}

///|
/// Adds a maintenance date to the set.
pub fn ECB::add_date(date : @time.Date) -> Unit {
  ecb_known_serials.insert(date.serial_number())
}

///|
/// Removes a maintenance date from the set.
pub fn ECB::remove_date(date : @time.Date) -> Unit {
  ecb_known_serials.remove(date.serial_number())
}

///|
/// Returns whether a date is a maintenance period start.
pub fn ECB::is_ecb_date(date : @time.Date) -> Bool raise @base.QlError {
  ECB::next_date(date=date.sub_days(1)) == date
}

///|
/// Returns whether a string is a valid ECB code.
pub fn ECB::is_ecb_code(code : String) -> Bool {
  if code.length() != 5 {
    return false
  }
  if month_number(code_month(code)) == 0 {
    return false
  }
  code[3] >= 48 && code[3] <= 57 && code[4] >= 48 && code[4] <= 57
}

///|
/// Returns the ECB maintenance date in the given month and year.
pub fn ECB::date_month(
  month : @time.Month,
  year : Int32,
) -> @time.Date raise @base.QlError {
  ECB::next_date(date=@time.Date::new(year, month.to_int(), 1).sub_days(1))
}

///|
/// Returns the maintenance date represented by an ECB code.
pub fn ECB::date(
  code : String,
  reference_date~ : @time.Date = Default::default(),
) -> @time.Date raise @base.QlError {
  @base.ql_require(ECB::is_ecb_code(code), "invalid ECB code")
  let reference = ecb_resolve_reference_date(reference_date)
  let month = month_number(code_month(code))
  let short_year = (code[3] - 48).to_int() * 10 + (code[4] - 48).to_int()
  let year = short_year + reference.year() - reference.year() % 100
  if year < @time.Date::min_date().year() {
    ECB::next_date(date=@time.Date::min_date())
  } else {
    ECB::next_date(date=@time.Date::new(year, month, 1).sub_days(1))
  }
}

///|
/// Returns the ECB code for a maintenance date.
pub fn ECB::code(date : @time.Date) -> String raise @base.QlError {
  @base.ql_require(ECB::is_ecb_date(date), "date is not a valid ECB date")
  let (year, month, _) = date.year_month_day()
  month_name(month) + pad_two(year % 100)
}

///|
/// Returns the first known maintenance date after the supplied date.
pub fn ECB::next_date(
  date~ : @time.Date = Default::default(),
) -> @time.Date raise @base.QlError {
  let reference = ecb_resolve_reference_date(date)
  for serial in ecb_known_serials {
    let candidate = @time.Date::from_serial(serial)
    if candidate > reference {
      return candidate
    }
  }
  @base.ql_fail("ECB dates after 2024 are unknown")
}

///|
/// Returns all known maintenance dates after the supplied date.
pub fn ECB::next_dates(
  date~ : @time.Date = Default::default(),
) -> Array[@time.Date] raise @base.QlError {
  let reference = ecb_resolve_reference_date(date)
  let result = []
  for serial in ecb_known_serials {
    let candidate = @time.Date::from_serial(serial)
    if candidate > reference {
      result.push(candidate)
    }
  }
  @base.ql_require(
    result.length() > 0,
    "no known ECB dates after supplied date",
  )
  result
}

///|
/// Returns the next maintenance date after the supplied ECB code.
pub fn ECB::next_date_from_code(
  code : String,
  reference_date~ : @time.Date = Default::default(),
) -> @time.Date raise @base.QlError {
  ECB::next_date(date=ECB::date(code, reference_date~))
}

///|
/// Returns the next maintenance dates after the supplied ECB code.
pub fn ECB::next_dates_from_code(
  code : String,
  reference_date~ : @time.Date = Default::default(),
) -> Array[@time.Date] raise @base.QlError {
  ECB::next_dates(date=ECB::date(code, reference_date~))
}

///|
/// Returns the next ECB code after the supplied date.
pub fn ECB::next_code(
  date~ : @time.Date = Default::default(),
) -> String raise @base.QlError {
  ECB::code(ECB::next_date(date~))
}

///|
/// Returns the next ECB code after the supplied code.
pub fn ECB::next_code_from_code(code : String) -> String raise @base.QlError {
  @base.ql_require(ECB::is_ecb_code(code), "invalid ECB code")
  let month = month_number(code_month(code))
  let year = (code[3] - 48).to_int() * 10 + (code[4] - 48).to_int()
  let next_month = if month == 12 { 1 } else { month + 1 }
  let next_year = if month == 12 { (year + 1) % 100 } else { year }
  month_name(next_month) + pad_two(next_year)
}

///|
fn month_number(text : String) -> Int32 {
  match uppercase(text) {
    "JAN" => 1
    "FEB" => 2
    "MAR" => 3
    "APR" => 4
    "MAY" => 5
    "JUN" => 6
    "JUL" => 7
    "AUG" => 8
    "SEP" => 9
    "OCT" => 10
    "NOV" => 11
    "DEC" => 12
    _ => 0
  }
}

///|
fn code_month(code : String) -> String {
  code[0].unsafe_to_char().to_string() +
  code[1].unsafe_to_char().to_string() +
  code[2].unsafe_to_char().to_string()
}

///|
fn month_name(month : Int32) -> String {
  match month {
    1 => "JAN"
    2 => "FEB"
    3 => "MAR"
    4 => "APR"
    5 => "MAY"
    6 => "JUN"
    7 => "JUL"
    8 => "AUG"
    9 => "SEP"
    10 => "OCT"
    11 => "NOV"
    12 => "DEC"
    _ => ""
  }
}

///|
fn uppercase(text : String) -> String {
  let mut output = ""
  for unit in text {
    let code = unit.to_int()
    let upper = if code >= 97 && code <= 122 { code - 32 } else { code }
    output += upper.unsafe_to_char().to_string()
  }
  output
}

///|
fn pad_two(number : Int32) -> String {
  if number < 10 {
    "0" + number.to_string()
  } else {
    number.to_string()
  }
}

///|
fn ecb_resolve_reference_date(
  date : @time.Date,
) -> @time.Date raise @base.QlError {
  if date.serial_number() != 0 {
    date
  } else {
    match @observe.Settings::current().evaluation_date() {
      Some(evaluation_date) => evaluation_date
      None => @time.Date::todays_date()
    }
  }
}
