// Ported from QuantLib v1.44 test-suite/exchangerate.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 StatPro Italia srl

///|
test "exchangerate.cpp::testDirect" {
  let eur = @currencies.eur_currency()
  let usd = @currencies.usd_currency()
  let rate = ExchangeRate::new(eur, usd, 1.2042)
  let first = Money::new(eur, 50000.0)
  let second = Money::new(usd, 100000.0)
  Settings::instance().set_conversion_type(ConversionType::NoConversion)
  let converted_first = rate.exchange(first)
  let expected_first = Money::new(usd, first.value() * rate.rate())
  assert_true(converted_first.close(expected_first))
  let converted_second = rate.exchange(second)
  let expected_second = Money::new(eur, second.value() / rate.rate())
  assert_true(converted_second.close(expected_second))
}

///|
test "exchangerate.cpp::testDerived" {
  let eur = @currencies.eur_currency()
  let usd = @currencies.usd_currency()
  let gbp = @currencies.gbp_currency()
  let eur_usd = ExchangeRate::new(eur, usd, 1.2042)
  let eur_gbp = ExchangeRate::new(eur, gbp, 0.6612)
  let derived = ExchangeRate::chain(eur_usd, eur_gbp)
  let first = Money::new(gbp, 50000.0)
  let second = Money::new(usd, 100000.0)
  Settings::instance().set_conversion_type(ConversionType::NoConversion)
  let converted_first = derived.exchange(first)
  let expected_first = Money::new(
    usd,
    first.value() * eur_usd.rate() / eur_gbp.rate(),
  )
  assert_true(converted_first.close(expected_first))
  let converted_second = derived.exchange(second)
  let expected_second = Money::new(
    gbp,
    second.value() * eur_gbp.rate() / eur_usd.rate(),
  )
  assert_true(converted_second.close(expected_second))
}

///|
test "exchangerate.cpp::testDirectLookup" {
  let manager = ExchangeRateManager::instance()
  manager.clear()
  let eur = @currencies.eur_currency()
  let usd = @currencies.usd_currency()
  let aug4 = @time.Date::new(2004, 8, 4)
  let aug5 = @time.Date::new(2004, 8, 5)
  let eur_usd1 = ExchangeRate::new(eur, usd, 1.1983)
  let eur_usd2 = ExchangeRate::new(usd, eur, 1.0 / 1.2042)
  manager.add(eur_usd1, start_date=aug4)
  manager.add(eur_usd2, start_date=aug5)
  @observe.Settings::set(evaluation_date=Some(aug4))
  Settings::instance().set_conversion_type(ConversionType::NoConversion)
  let eur_money = Money::new(eur, 50000.0)
  let usd_money = Money::new(usd, 100000.0)
  let first = manager
    .lookup(eur, usd, date=aug4, type_=Type::Direct)
    .exchange(eur_money)
  assert_true(first.close(Money::new(usd, eur_money.value() * eur_usd1.rate())))
  let null_date_rate = manager.lookup(
    eur,
    usd,
    date=Default::default(),
    type_=Type::Direct,
  )
  assert_true(null_date_rate.rate() == eur_usd1.rate())
  let second = manager
    .lookup(eur, usd, date=aug5, type_=Type::Direct)
    .exchange(eur_money)
  assert_true(
    second.close(Money::new(usd, eur_money.value() / eur_usd2.rate())),
  )
  let third = manager
    .lookup(usd, eur, date=aug4, type_=Type::Direct)
    .exchange(usd_money)
  assert_true(third.close(Money::new(eur, usd_money.value() / eur_usd1.rate())))
  let fourth = manager
    .lookup(usd, eur, date=aug5, type_=Type::Direct)
    .exchange(usd_money)
  assert_true(
    fourth.close(Money::new(eur, usd_money.value() * eur_usd2.rate())),
  )
}

///|
test "exchangerate.cpp::testTriangulatedLookup" {
  let manager = ExchangeRateManager::instance()
  manager.clear()
  let eur = @currencies.eur_currency()
  let usd = @currencies.usd_currency()
  let itl = @currencies.itl_currency()
  let aug4 = @time.Date::new(2004, 8, 4)
  let aug5 = @time.Date::new(2004, 8, 5)
  let first_rate = ExchangeRate::new(eur, usd, 1.1983)
  let second_rate = ExchangeRate::new(eur, usd, 1.2042)
  manager.add(first_rate, start_date=aug4)
  manager.add(second_rate, start_date=aug5)
  Settings::instance().set_conversion_type(ConversionType::NoConversion)
  let itl_money = Money::new(itl, 50000000.0)
  let usd_money = Money::new(usd, 100000.0)
  assert_true(
    manager
    .lookup(itl, usd, date=aug4)
    .exchange(itl_money)
    .close(Money::new(usd, itl_money.value() * first_rate.rate() / 1936.27)),
  )
  assert_true(
    manager
    .lookup(itl, usd, date=aug5)
    .exchange(itl_money)
    .close(Money::new(usd, itl_money.value() * second_rate.rate() / 1936.27)),
  )
  assert_true(
    manager
    .lookup(usd, itl, date=aug4)
    .exchange(usd_money)
    .close(Money::new(itl, usd_money.value() * 1936.27 / first_rate.rate())),
  )
  assert_true(
    manager
    .lookup(usd, itl, date=aug5)
    .exchange(usd_money)
    .close(Money::new(itl, usd_money.value() * 1936.27 / second_rate.rate())),
  )
}

///|
test "exchangerate.cpp::testSmartLookup" {
  let manager = ExchangeRateManager::instance()
  manager.clear()
  let eur = @currencies.eur_currency()
  let usd = @currencies.usd_currency()
  let gbp = @currencies.gbp_currency()
  let chf = @currencies.chf_currency()
  let sek = @currencies.sek_currency()
  let jpy = @currencies.jpy_currency()
  let aug4 = @time.Date::new(2004, 8, 4)
  let aug5 = @time.Date::new(2004, 8, 5)
  let eur_usd1 = ExchangeRate::new(eur, usd, 1.1983)
  let eur_usd2 = ExchangeRate::new(usd, eur, 1.0 / 1.2042)
  let eur_gbp1 = ExchangeRate::new(gbp, eur, 1.0 / 0.6596)
  let eur_gbp2 = ExchangeRate::new(eur, gbp, 0.6612)
  let usd_chf1 = ExchangeRate::new(usd, chf, 1.2847)
  let usd_chf2 = ExchangeRate::new(chf, usd, 1.0 / 1.2774)
  let chf_sek1 = ExchangeRate::new(sek, chf, 0.1674)
  let chf_sek2 = ExchangeRate::new(chf, sek, 1.0 / 0.1677)
  let jpy_sek1 = ExchangeRate::new(sek, jpy, 14.5450)
  let jpy_sek2 = ExchangeRate::new(jpy, sek, 1.0 / 14.6110)
  for rate in [eur_usd1, eur_gbp1, usd_chf1, chf_sek1, jpy_sek1] {
    manager.add(rate, start_date=aug4)
  }
  for rate in [eur_usd2, eur_gbp2, usd_chf2, chf_sek2, jpy_sek2] {
    manager.add(rate, start_date=aug5)
  }
  Settings::instance().set_conversion_type(ConversionType::NoConversion)
  let usd_money = Money::new(usd, 100000.0)
  let eur_money = Money::new(eur, 100000.0)
  let gbp_money = Money::new(gbp, 100000.0)
  let sek_money = Money::new(sek, 100000.0)
  let jpy_money = Money::new(jpy, 100000.0)
  assert_true(
    manager
    .lookup(usd, sek, date=aug4)
    .exchange(usd_money)
    .close(
      Money::new(sek, usd_money.value() * usd_chf1.rate() / chf_sek1.rate()),
    ),
  )
  assert_true(
    manager
    .lookup(sek, usd, date=aug5)
    .exchange(sek_money)
    .close(
      Money::new(usd, sek_money.value() * usd_chf2.rate() / chf_sek2.rate()),
    ),
  )
  assert_true(
    manager
    .lookup(eur, sek, date=aug4)
    .exchange(eur_money)
    .close(
      Money::new(
        sek,
        eur_money.value() * eur_usd1.rate() * usd_chf1.rate() / chf_sek1.rate(),
      ),
    ),
  )
  assert_true(
    manager
    .lookup(sek, eur, date=aug5)
    .exchange(sek_money)
    .close(
      Money::new(
        eur,
        sek_money.value() * eur_usd2.rate() * usd_chf2.rate() / chf_sek2.rate(),
      ),
    ),
  )
  assert_true(
    manager
    .lookup(eur, jpy, date=aug4)
    .exchange(eur_money)
    .close(
      Money::new(
        jpy,
        eur_money.value() *
        eur_usd1.rate() *
        usd_chf1.rate() *
        jpy_sek1.rate() /
        chf_sek1.rate(),
      ),
    ),
  )
  assert_true(
    manager
    .lookup(jpy, eur, date=aug5)
    .exchange(jpy_money)
    .close(
      Money::new(
        eur,
        jpy_money.value() *
        jpy_sek2.rate() *
        eur_usd2.rate() *
        usd_chf2.rate() /
        chf_sek2.rate(),
      ),
    ),
  )
  assert_true(
    manager
    .lookup(gbp, jpy, date=aug4)
    .exchange(gbp_money)
    .close(
      Money::new(
        jpy,
        gbp_money.value() *
        eur_gbp1.rate() *
        eur_usd1.rate() *
        usd_chf1.rate() *
        jpy_sek1.rate() /
        chf_sek1.rate(),
      ),
    ),
  )
  assert_true(
    manager
    .lookup(jpy, gbp, date=aug5)
    .exchange(jpy_money)
    .close(
      Money::new(
        gbp,
        jpy_money.value() *
        jpy_sek2.rate() *
        eur_usd2.rate() *
        usd_chf2.rate() *
        eur_gbp2.rate() /
        chf_sek2.rate(),
      ),
    ),
  )
}
