// Ported from QuantLib v1.44 test-suite/currency.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 Marcin Rybacki

///|
test "currency.cpp::testBespokeConstructor" {
  let name = "Some Currency"
  let code = "CCY"
  let symbol = "#"
  let currency = @currency.Currency::new(
    name,
    code,
    100,
    symbol,
    "",
    100,
    @math.Rounding::new(),
  )
  assert_false(currency.empty())
  assert_eq(currency.name(), name)
  assert_eq(currency.code(), code)
  assert_eq(currency.symbol(), symbol)
}

///|
test "minor unit codes are sorted, unique and independent of caller arrays" {
  let codes = ["GBp", "GBX", "GBp"]
  let currency = @currency.Currency::new(
    "Pound",
    "GBP",
    826,
    "GBP",
    "p",
    100,
    @math.Rounding::new(),
    minor_unit_codes=codes,
  )
  codes[1] = "changed"
  let result = currency.minor_unit_codes()
  assert_eq(result, ["GBX", "GBp"])
  result.clear()
  assert_eq(currency.minor_unit_codes(), ["GBX", "GBp"])
}

///|
test "empty placeholder and currency identity" {
  let empty : @currency.Currency = Default::default()
  assert_true(empty.empty())
  assert_true(empty == Default::default())
  assert_eq(Show::to_string(empty), "null currency")
  let message = empty.name() catch {
    @base.QlError::Requirement(message) => message
    _ => fail("expected requirement error")
  }
  assert_eq(message, "no currency data provided")
  let rounding = @math.closest_rounding(2)
  let first = @currency.Currency::new("", "A", 1, "", "", 1, rounding)
  let second = @currency.Currency::new(
    "",
    "B",
    2,
    "B",
    "b",
    50,
    rounding,
    triangulation_currency=first,
  )
  assert_true(empty != first)
  assert_true(first == second)
  assert_eq(Show::to_string(second), "B")
  assert_true(first.triangulation_currency().empty())
  assert_true(first.minor_unit_codes().is_empty())
  assert_eq(second.triangulation_currency().code(), "A")
  assert_eq(second.fraction_symbol(), "b")
  assert_eq(second.fractions_per_unit(), 50)
  assert_eq(second.numeric_code(), 2)
  assert_eq(second.rounding().precision(), 2)
}
