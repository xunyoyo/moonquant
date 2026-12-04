// Ported from QuantLib v1.44 ql/types.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005 StatPro Italia srl

///|
test "QuantLib integer aliases preserve width and signedness" {
  let integer : @base.Integer = -2147483648
  let big_integer : @base.BigInteger = -9223372036854775808L
  let natural : @base.Natural = 4294967295U
  let big_natural : @base.BigNatural = 18446744073709551615UL
  let values = [integer]
  let size : @base.Size = values.length()
  assert_eq(integer, -2147483648)
  assert_eq(big_integer, -9223372036854775808L)
  assert_eq(natural, 4294967295U)
  assert_eq(big_natural, 18446744073709551615UL)
  assert_eq(size, 1)
}

///|
test "QuantLib real aliases share Double type identity" {
  let value : Double = 0.125
  let real : @base.Real = value
  let decimal : @base.Decimal = real
  let time : @base.Time = real
  let discount_factor : @base.DiscountFactor = real
  let rate : @base.Rate = real
  let spread : @base.Spread = real
  let volatility : @base.Volatility = real
  let probability : @base.Probability = real
  let aliases : Array[Double] = [
    real, decimal, time, discount_factor, rate, spread, volatility, probability,
  ]
  for actual in aliases {
    assert_eq(actual, value)
  }
}
