// Ported from QuantLib v1.44 ql/time/imm.hpp.
// Ported from QuantLib v1.44 ql/time/imm.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl
// Copyright (C) 2004, 2005, 2006 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni

///|
/// Main-cycle IMM futures month codes.
#derive(Eq, Debug)
pub(all) enum Month {
  F
  G
  H
  J
  K
  M
  N
  Q
  U
  V
  X
  Z
}

///|
pub fn Month::to_int(self : Month) -> Int32 {
  match self {
    F => 1
    G => 2
    H => 3
    J => 4
    K => 5
    M => 6
    N => 7
    Q => 8
    U => 9
    V => 10
    X => 11
    Z => 12
  }
}

///|
pub fn Month::from_int(value : Int32) -> Month raise @base.QlError {
  match value {
    1 => F
    2 => G
    3 => H
    4 => J
    5 => K
    6 => M
    7 => N
    8 => Q
    9 => U
    10 => V
    11 => X
    12 => Z
    _ => @base.ql_fail("invalid IMM month")
  }
}

///|
/// Static IMM date and code operations from QuantLib's IMM utility.
pub struct IMM {}

///|
/// Returns whether `date` is an IMM Wednesday, optionally restricted to the
/// quarterly main cycle.
pub fn IMM::is_imm_date(date : @time.Date, main_cycle~ : Bool = true) -> Bool {
  if date.weekday() != @time.Wednesday || date.day() < 15 || date.day() > 21 {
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
/// Returns whether `code` has a valid IMM month letter and one digit year.
pub fn IMM::is_imm_code(code : String, main_cycle~ : Bool = true) -> Bool {
  if code.length() != 2 {
    return false
  }
  let digit_ok = match code[1] {
    48 | 49 | 50 | 51 | 52 | 53 | 54 | 55 | 56 | 57 => true
    _ => false
  }
  if !digit_ok {
    return false
  }
  let letter = code[0]
  if main_cycle {
    letter == 72 ||
    letter == 104 ||
    letter == 77 ||
    letter == 109 ||
    letter == 85 ||
    letter == 117 ||
    letter == 90 ||
    letter == 122
  } else {
    match letter {
      70
      | 102
      | 71
      | 103
      | 72
      | 104
      | 74
      | 106
      | 75
      | 107
      | 77
      | 109
      | 78
      | 110
      | 81
      | 113
      | 85
      | 117
      | 86
      | 118
      | 88
      | 120
      | 90
      | 122 => true
      _ => false
    }
  }
}

///|
/// Returns the IMM code for an IMM date, raising when the date is not an IMM
/// Wednesday.
pub fn IMM::code(date : @time.Date) -> String raise @base.QlError {
  @base.ql_require(
    IMM::is_imm_date(date, main_cycle=false),
    "date is not an IMM date",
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
    _ => @base.ql_fail("not an IMM month (and it should have been)")
  }
  letter + (date.year() % 10).to_string()
}

///|
/// Returns the IMM date for `code`. If `reference_date` is null, the current
/// evaluation date is used, falling back to today's date when none is set.
pub fn IMM::date(
  code : String,
  reference_date~ : @time.Date = Default::default(),
) -> @time.Date raise @base.QlError {
  @base.ql_require(IMM::is_imm_code(code, main_cycle=false), "invalid IMM code")
  let reference = resolve_reference_date(reference_date)
  let month_letter = uppercase_code_unit(code[0])
  let month = match month_letter {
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
    _ => @base.ql_fail("invalid IMM month letter")
  }
  let digit = code_digit(code[1])
  let reference_year = reference.year()
  let mut year = digit
  if year == 0 && reference_year <= 1909 {
    year += 10
  }
  let last_digit = reference_year % 10
  year += reference_year - last_digit
  let first_of_month = @time.Date::new(year, month, 1)
  let result = IMM::next_date(date=first_of_month, main_cycle=false)
  if result < reference {
    IMM::next_date(date=@time.Date::new(year + 10, month, 1), main_cycle=false)
  } else {
    result
  }
}

///|
/// Returns the first IMM date after `date`, or after the evaluation date when
/// `date` is null.
pub fn IMM::next_date(
  date~ : @time.Date = Default::default(),
  main_cycle~ : Bool = true,
) -> @time.Date raise @base.QlError {
  let reference = resolve_reference_date(date)
  let mut year = reference.year()
  let mut month = reference.month()
  let offset = if main_cycle { 3 } else { 1 }
  let mut skip_months = offset - month % offset
  if skip_months != offset || reference.day() > 21 {
    skip_months += month
    if skip_months <= 12 {
      month = skip_months
    } else {
      month = skip_months - 12
      year += 1
    }
  }
  let candidate = @time.Date::nth_weekday(
    3,
    @time.Wednesday,
    @time.Month::from_int(month),
    year,
  )
  if candidate <= reference {
    let after_21st = @time.Date::new(year, month, 22)
    IMM::next_date(date=after_21st, main_cycle~)
  } else {
    candidate
  }
}

///|
/// Returns the first IMM date after the date represented by `code`.
pub fn IMM::next_date_from_code(
  code : String,
  main_cycle~ : Bool = true,
  reference_date~ : @time.Date = Default::default(),
) -> @time.Date raise @base.QlError {
  let imm_date = IMM::date(code, reference_date~)
  IMM::next_date(date=imm_date.add_days(1), main_cycle~)
}

///|
/// Returns the code for the first IMM date after `date`.
pub fn IMM::next_code(
  date~ : @time.Date = Default::default(),
  main_cycle~ : Bool = true,
) -> String raise @base.QlError {
  IMM::code(IMM::next_date(date~, main_cycle~))
}

///|
/// Returns the code for the first IMM date after the date represented by
/// `code`.
pub fn IMM::next_code_from_code(
  code : String,
  main_cycle~ : Bool = true,
  reference_date~ : @time.Date = Default::default(),
) -> String raise @base.QlError {
  IMM::code(IMM::next_date_from_code(code, main_cycle~, reference_date~))
}

///|
fn resolve_reference_date(date : @time.Date) -> @time.Date raise @base.QlError {
  if date.serial_number() != 0 {
    date
  } else {
    match @observe.Settings::current().evaluation_date() {
      Some(evaluation_date) => evaluation_date
      None => @time.Date::todays_date()
    }
  }
}

///|
fn uppercase_code_unit(letter : UInt16) -> UInt16 {
  if letter >= 97 && letter <= 122 {
    letter - 32
  } else {
    letter
  }
}

///|
fn code_digit(digit : UInt16) -> Int32 {
  match digit {
    48 => 0
    49 => 1
    50 => 2
    51 => 3
    52 => 4
    53 => 5
    54 => 6
    55 => 7
    56 => 8
    57 => 9
    _ => 0
  }
}
