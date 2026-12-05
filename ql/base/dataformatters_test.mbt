// Ported from QuantLib v1.44 ql/utilities/dataformatters.hpp.
// Ported from QuantLib v1.44 ql/utilities/dataformatters.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2009 StatPro Italia srl
// Copyright (C) 2005 StatPro Italia srl

///|
test "checknull uses the sentinel and delegates other values to Show" {
  let missing : @base.Real = @base.null()
  assert_eq("\{@base.checknull(missing)}", "null")
  assert_eq("\{@base.checknull(2147483647L)}", "null")
  assert_eq("\{@base.checknull(17U)}", "17")
  assert_eq("\{@base.checknull(0.125)}", "0.125")
}

///|
test "ordinal applies the source exceptions to exactly 11, 12 and 13" {
  for
    row in [
      (0, "0th"),
      (1, "1st"),
      (2, "2nd"),
      (3, "3rd"),
      (4, "4th"),
      (11, "11th"),
      (12, "12th"),
      (13, "13th"),
      (21, "21st"),
      (111, "111st"),
      (112, "112nd"),
      (113, "113rd"),
    ] {
    let (value, expected) = row
    assert_eq("\{@base.ordinal(value)}", expected)
  }
}

///|
test "power_of_two handles zero, odd coefficients and signed and unsigned shifts" {
  assert_eq("\{@base.power_of_two(0)}", "0*2^0")
  assert_eq("\{@base.power_of_two(7)}", "7*2^0")
  assert_eq("\{@base.power_of_two(-24)}", "-3*2^3")
  assert_eq("\{@base.power_of_two(24U)}", "3*2^3")
  assert_eq("\{@base.power_of_two(-9223372036854775808L)}", "-1*2^63")
  assert_eq("\{@base.power_of_two(0x8000_0000_0000_0000UL)}", "1*2^63")
  assert_eq("\{@base.power_of_two(2147483647UL)}", "null")
}

///|
test "percent, rate and volatility share fixed-point and null output" {
  let missing : @base.Real = @base.null()
  assert_eq("\{@base.percent(0.0125)}", "1.250000 %")
  assert_eq("\{@base.rate(-0.0125)}", "-1.250000 %")
  assert_eq("\{@base.volatility(0.25)}", "25.000000 %")
  assert_eq("\{@base.percent(missing)}", "null")
  assert_eq("\{@base.rate(missing)}", "null")
  assert_eq("\{@base.volatility(missing)}", "null")
  assert_eq("\{@base.percent(-0.0)}", "-0.000000 %")
}

///|
test "percent preserves fixed-point rounding and the adjusted field width" {
  assert_eq(@base.percent(0.00125).format(precision=2, width=10), "    0.12 %")
  assert_eq(@base.percent(0.00375).format(precision=2), "0.38 %")
  assert_eq(@base.percent(0.02675).format(precision=2), "2.67 %")
  assert_eq(@base.percent(-0.00001).format(precision=2), "-0.00 %")
  assert_eq(@base.percent(0.0).format(precision=0, width=2), " 0 %")
  assert_eq(
    @base.percent(1.0e20).format(precision=2),
    "10000000000000000000000.00 %",
  )
  assert_eq(@base.percent(@base.QL_MAX_REAL).format(), "inf %")
  assert_eq(@base.percent(@base.null()).format(width=10), "    null")
}

///|
test "sequence writes the selected range in order and retains the original delimiters" {
  let values = [5, 3, 1, 0]
  let holder = @base.sequence(values[1:3])
  assert_eq("\{holder} \{holder}", "( 3 1 ) ( 3 1 )")
  assert_eq("\{@base.sequence(values[:0])}", "( )")
}
