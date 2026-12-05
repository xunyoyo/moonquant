// Ported from QuantLib v1.44 ql/time/daycounters/yearfractiontodate.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023, 2026 Klaus Spanderen

///|
test "year_fraction_to_date rounds day offsets away from zero at a tie" {
  assert_eq(rounded_day_offset(0.5), 1)
  assert_eq(rounded_day_offset(-0.5), -1)
  assert_eq(rounded_day_offset(-0.49999999999999994), 0)
  assert_eq(rounded_day_offset(-1.5), -2)
}

///|
test "year_fraction_to_date checks rounded offsets before Int conversion" {
  assert_eq(rounded_day_offset(2147483647.25), @base.QL_MAX_INTEGER)
  assert_eq(rounded_day_offset(-2147483648.25), @base.QL_MIN_INTEGER)
  for days in [2147483647.5, -2147483648.5, 1.0 / 0.0, 0.0 / 0.0] {
    let result = Ok(rounded_day_offset(days)) catch { error => Err(error) }
    assert_true(
      result
      is Err(
        @base.QlError::Requirement("rounded day offset is out of integer range"),
      ),
    )
  }
}
