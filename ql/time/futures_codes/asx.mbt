// Ported from QuantLib v1.44 ql/time/asx.hpp.
// Ported from QuantLib v1.44 ql/time/asx.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl
// Copyright (C) 2004, 2005, 2006 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2015 Maddalena Zanzi

///|
pub struct ASX {}

///|
pub fn ASX::is_asx_date(date : @time.Date, main_cycle~ : Bool = true) -> Bool {
  if date.weekday() != @time.Friday || date.day() < 8 || date.day() > 14 {
    return false
  }
  if !main_cycle {
    return true
  }
  match date.month() {
    3 | 6 | 9 | 12 => true
    _ => false
  }
}

///|
pub fn ASX::is_asx_code(code : String, main_cycle~ : Bool = true) -> Bool {
  if code.length() != 2 {
    return false
  }
  let digit = code[1]
  if digit < 48 || digit > 57 {
    return false
  }
  let letter = uppercase_code_unit(code[0])
  if main_cycle {
    letter == 72 || letter == 77 || letter == 85 || letter == 90
  } else {
    match letter {
      70 | 71 | 72 | 74 | 75 | 77 | 78 | 81 | 85 | 86 | 88 | 90 => true
      _ => false
    }
  }
}

///|
pub fn ASX::code(date : @time.Date) -> String raise @base.QlError {
  @base.ql_require(
    ASX::is_asx_date(date, main_cycle=false),
    "date is not an ASX date",
  )
  let letter = match date.month() {
    1 => "F"
    2 => "G"
    3 => "H"
    4 => "J"
    5 => "K"
    6 => "M"
    7 => "N"
    8 => "Q"
    9 => "U"
    10 => "V"
    11 => "X"
    12 => "Z"
    _ => @base.ql_fail("invalid ASX month")
  }
  letter + (date.year() % 10).to_string()
}

///|
pub fn ASX::date(
  code : String,
  reference_date~ : @time.Date = Default::default(),
) -> @time.Date raise @base.QlError {
  @base.ql_require(ASX::is_asx_code(code, main_cycle=false), "invalid ASX code")
  let reference = resolve_reference_date(reference_date)
  let letter = uppercase_code_unit(code[0])
  let month = match letter {
    70 => 1
    71 => 2
    72 => 3
    74 => 4
    75 => 5
    77 => 6
    78 => 7
    81 => 8
    85 => 9
    86 => 10
    88 => 11
    90 => 12
    _ => @base.ql_fail("invalid ASX month")
  }
  let digit = (code[1] - 48).to_int()
  let mut year = digit
  if year == 0 && reference.year() <= 1909 {
    year += 10
  }
  year += reference.year() - reference.year() % 10
  let result = ASX::next_date(
    date=@time.Date::new(year, month, 1),
    main_cycle=false,
  )
  if result >= reference {
    result
  } else {
    ASX::next_date(date=@time.Date::new(year + 10, month, 1), main_cycle=false)
  }
}

///|
pub fn ASX::next_date(
  date~ : @time.Date = Default::default(),
  main_cycle~ : Bool = true,
) -> @time.Date raise @base.QlError {
  let reference = resolve_reference_date(date)
  let mut year = reference.year()
  let mut month = reference.month()
  let offset = if main_cycle { 3 } else { 1 }
  let mut skip = offset - month % offset
  if skip != offset || reference.day() > 14 {
    skip += month
    if skip <= 12 {
      month = skip
    } else {
      month = skip - 12
      year += 1
    }
  }
  let candidate = @time.Date::nth_weekday(
    2,
    @time.Friday,
    @time.Month::from_int(month),
    year,
  )
  if candidate <= reference {
    ASX::next_date(date=@time.Date::new(year, month, 15), main_cycle~)
  } else {
    candidate
  }
}

///|
pub fn ASX::next_date_from_code(
  code : String,
  main_cycle~ : Bool = true,
  reference_date~ : @time.Date = Default::default(),
) -> @time.Date raise @base.QlError {
  ASX::next_date(date=ASX::date(code, reference_date~).add_days(1), main_cycle~)
}

///|
pub fn ASX::next_code(
  date~ : @time.Date = Default::default(),
  main_cycle~ : Bool = true,
) -> String raise @base.QlError {
  ASX::code(ASX::next_date(date~, main_cycle~))
}

///|
pub fn ASX::next_code_from_code(
  code : String,
  main_cycle~ : Bool = true,
  reference_date~ : @time.Date = Default::default(),
) -> String raise @base.QlError {
  ASX::code(ASX::next_date_from_code(code, main_cycle~, reference_date~))
}
