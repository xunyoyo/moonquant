// Ported from QuantLib v1.44 test-suite/money.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 StatPro Italia srl

///|
fn same_currency_and_values_are_close(lhs : Money, rhs : Money) -> Bool {
  lhs.currency() == rhs.currency() && (lhs.value() - rhs.value()).abs() < 0.01
}

///|
fn prepare_money_test() -> (
  ExchangeRateManager,
  @currency.Currency,
  @currency.Currency,
  @currency.Currency,
) raise @base.QlError {
  let manager = ExchangeRateManager::instance()
  manager.clear()
  @observe.Settings::set(evaluation_date=Some(@time.Date::new(2004, 8, 4)))
  Settings::instance().set_conversion_type(ConversionType::NoConversion)
  let eur = @currencies.eur_currency()
  let gbp = @currencies.gbp_currency()
  let usd = @currencies.usd_currency()
  let eur_usd = ExchangeRate::new(eur, usd, 1.2042)
  let eur_gbp = ExchangeRate::new(eur, gbp, 0.6612)
  manager.add(eur_usd)
  manager.add(eur_gbp)
  (manager, eur, gbp, usd)
}

///|
test "money.cpp::testNone" {
  let (manager, eur, _, _) = prepare_money_test()
  let m1 = Money::new(eur, 50000.0)
  let m2 = Money::new(eur, 100000.0)
  let m3 = Money::new(eur, 500000.0)
  Settings::instance().set_conversion_type(ConversionType::NoConversion)
  let calculated = m1
    .multiply(3.0)
    .add(m2.multiply(2.5))
    .subtract(m3.divide(5.0))
    .add(m1.multiply(m2.ratio(m3)))
  let expected_value = m1.value() * 3.0 +
    2.5 * m2.value() -
    m3.value() / 5.0 +
    m1.value() * (m2.value() / m3.value())
  let expected = Money::new(eur, expected_value)
  assert_true(same_currency_and_values_are_close(calculated, expected))
  manager.clear()
}

///|
test "money.cpp::testBaseCurrency" {
  let (manager, eur, gbp, usd) = prepare_money_test()
  let gbp_money = Money::new(gbp, 50000.0)
  let eur_money = Money::new(eur, 100000.0)
  let usd_money = Money::new(usd, 500000.0)
  let eur_gbp = 0.6612
  let eur_usd = 1.2042
  Settings::instance().set_conversion_type(
    ConversionType::BaseCurrencyConversion,
  )
  Settings::instance().set_base_currency(eur)
  let calculated = gbp_money
    .multiply(3.0)
    .add(eur_money.multiply(2.5))
    .subtract(usd_money.divide(5.0))
    .add(gbp_money.multiply(eur_money.ratio(usd_money)))
  let gbp_to_eur = gbp_money.value() / eur_gbp
  let usd_to_eur = usd_money.value() / eur_usd
  let expected_value = gbp_to_eur * 3.0 +
    2.5 * eur_money.value() -
    usd_to_eur / 5.0 +
    gbp_to_eur * eur_money.value() / usd_to_eur
  let expected = Money::new(eur, expected_value)
  Settings::instance().set_conversion_type(ConversionType::NoConversion)
  manager.clear()
  assert_true(same_currency_and_values_are_close(calculated, expected))
}

///|
test "money.cpp::testAutomated" {
  let (manager, eur, gbp, usd) = prepare_money_test()
  let gbp_money = Money::new(gbp, 50000.0)
  let eur_money = Money::new(eur, 100000.0)
  let usd_money = Money::new(usd, 500000.0)
  let eur_gbp = 0.6612
  let eur_usd = 1.2042
  Settings::instance().set_conversion_type(ConversionType::AutomatedConversion)
  let calculated = gbp_money
    .multiply(3.0)
    .add(eur_money.multiply(2.5))
    .subtract(usd_money.divide(5.0))
    .add(gbp_money.multiply(eur_money.ratio(usd_money)))
  let eur_to_gbp = eur_money.value() * eur_gbp
  let usd_to_eur = usd_money.value() / eur_usd
  let usd_to_gbp = usd_money.value() * eur_gbp / eur_usd
  let expected_value = gbp_money.value() * 3.0 +
    2.5 * eur_to_gbp -
    usd_to_gbp / 5.0 +
    gbp_money.value() * eur_money.value() / usd_to_eur
  let expected = Money::new(gbp, expected_value)
  Settings::instance().set_conversion_type(ConversionType::NoConversion)
  manager.clear()
  assert_true(same_currency_and_values_are_close(calculated, expected))
}

///|
test "money.cpp::testComparisons" {
  let (manager, eur, gbp, usd) = prepare_money_test()
  let eur_usd = ExchangeRate::new(eur, usd, 1.2042)
  let eur_gbp = ExchangeRate::new(eur, gbp, 0.6612)
  manager.add(eur_usd)
  manager.add(eur_gbp)
  for
    mode in [
      ConversionType::AutomatedConversion,
      ConversionType::NoConversion,
      ConversionType::BaseCurrencyConversion,
    ] {
    manager.add(eur_usd)
    manager.add(eur_gbp)
    Settings::instance().set_conversion_type(mode)
    if mode == ConversionType::BaseCurrencyConversion {
      Settings::instance().set_base_currency(eur)
    }
    assert_true(Money::new(eur, 123.45).equal(Money::new(eur, 123.45)))
    if mode != ConversionType::NoConversion {
      assert_true(Money::new(eur, 1.0).equal(Money::new(usd, eur_usd.rate())))
    }
    assert_false(Money::new(eur, 1.0).equal(Money::new(eur, 2.0)))
    if mode != ConversionType::NoConversion {
      assert_false(Money::new(eur, 1.0).equal(Money::new(usd, 100.0)))
    }
    assert_true(Money::new(eur, 1.0).less_than(Money::new(eur, 2.0)))
    if mode != ConversionType::NoConversion {
      assert_true(Money::new(eur, 1.0).less_than(Money::new(usd, 100.0)))
    }
    assert_true(Money::new(eur, 1.0).less_equal(Money::new(eur, 2.0)))
    assert_true(Money::new(eur, 2.0).greater_equal(Money::new(eur, 2.0)))
    if mode != ConversionType::NoConversion {
      assert_true(Money::new(eur, 1.0).less_equal(Money::new(usd, 100.0)))
    }
    assert_true(Money::new(eur, 2.0).greater_than(Money::new(eur, 1.0)))
    if mode != ConversionType::NoConversion {
      assert_true(Money::new(eur, 100.0).greater_than(Money::new(usd, 1.0)))
    }
    assert_true(Money::new(eur, 2.0).greater_equal(Money::new(eur, 1.0)))
    assert_true(Money::new(eur, 2.0).less_equal(Money::new(eur, 2.0)))
    if mode != ConversionType::NoConversion {
      assert_true(Money::new(eur, 100.0).greater_equal(Money::new(usd, 1.0)))
    }
    assert_true(Money::new(eur, 1.0).close(Money::new(eur, 1.0)))
    assert_true(Money::new(eur, 1.0 + 1.0e-15).close(Money::new(eur, 1.0)))
    assert_true(Money::new(eur, 1.0).close_enough(Money::new(eur, 1.0)))
    assert_true(
      Money::new(eur, 1.0 + 1.0e-15).close_enough(Money::new(eur, 1.0)),
    )
    if mode != ConversionType::NoConversion {
      let equivalent_usd = Money::new(usd, eur_usd.rate())
      assert_true(Money::new(eur, 1.0).close(equivalent_usd))
      assert_true(Money::new(eur, 1.0 + 1.0e-15).close(equivalent_usd))
      assert_true(Money::new(eur, 1.0).close_enough(equivalent_usd))
      assert_true(Money::new(eur, 1.0 + 1.0e-15).close_enough(equivalent_usd))
    }
    manager.clear()
    Settings::instance().set_conversion_type(ConversionType::NoConversion)
  }
}
