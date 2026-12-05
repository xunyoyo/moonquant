// Ported from QuantLib v1.44 test-suite/prices.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2006 Joseph Wang

///|
fn assert_interval_price_equal(
  lhs : @fixings.IntervalPrice,
  rhs : @fixings.IntervalPrice,
) -> Unit raise {
  assert_eq(lhs.value(@fixings.Open), rhs.value(@fixings.Open))
  assert_eq(lhs.value(@fixings.Close), rhs.value(@fixings.Close))
  assert_eq(lhs.value(@fixings.High), rhs.value(@fixings.High))
  assert_eq(lhs.value(@fixings.Low), rhs.value(@fixings.Low))
}

///|
fn create_interval_price_series() -> @fixings.TimeSeries[@fixings.IntervalPrice] raise {
  let dates = [
    @time.Date::new(2001, 1, 1),
    @time.Date::new(2003, 3, 3),
    @time.Date::new(2002, 2, 2),
  ]
  @fixings.IntervalPrice::make_series(
    dates,
    [11.0, 13.0, 12.0],
    [21.0, 23.0, 22.0],
    [31.0, 33.0, 32.0],
    [41.0, 43.0, 42.0],
  )
}

///|
test "prices.cpp::testMidEquivalent" {
  @testkit.assert_close_fraction(
    @fixings.mid_equivalent(1.0, 2.0, 3.0, 4.0),
    1.5,
    1.0e-14,
  )
  @testkit.assert_close_fraction(
    @fixings.mid_equivalent(1.0, 2.0, 0.0, 4.0),
    1.5,
    1.0e-14,
  )
  @testkit.assert_close_fraction(
    @fixings.mid_equivalent(1.0, 2.0, 3.0, 0.0),
    1.5,
    1.0e-14,
  )
  @testkit.assert_close_fraction(
    @fixings.mid_equivalent(1.0, 2.0, 0.0, 0.0),
    1.5,
    1.0e-14,
  )

  assert_eq(@fixings.mid_equivalent(1.0, 0.0, 3.0, 4.0), 1.0)
  assert_eq(@fixings.mid_equivalent(1.0, 0.0, 0.0, 4.0), 1.0)
  assert_eq(@fixings.mid_equivalent(1.0, 0.0, 3.0, 0.0), 1.0)
  assert_eq(@fixings.mid_equivalent(1.0, 0.0, 0.0, 0.0), 1.0)

  assert_eq(@fixings.mid_equivalent(0.0, 2.0, 3.0, 4.0), 2.0)
  assert_eq(@fixings.mid_equivalent(0.0, 2.0, 0.0, 4.0), 2.0)
  assert_eq(@fixings.mid_equivalent(0.0, 2.0, 3.0, 0.0), 2.0)
  assert_eq(@fixings.mid_equivalent(0.0, 2.0, 0.0, 0.0), 2.0)

  assert_eq(@fixings.mid_equivalent(0.0, 0.0, 3.0, 4.0), 3.0)
  assert_eq(@fixings.mid_equivalent(0.0, 0.0, 0.0, 4.0), 4.0)
  assert_eq(@fixings.mid_equivalent(0.0, 0.0, 3.0, 0.0), 3.0)

  let invalid = Ok(@fixings.mid_equivalent(0.0, 0.0, 0.0, 0.0)) catch {
    error => Err(error)
  }
  assert_true(invalid is Err(@base.QlError::Requirement(_)))
}

///|
test "prices.cpp::testMidSafe" {
  @testkit.assert_close_fraction(@fixings.mid_safe(1.0, 2.0), 1.5, 1.0e-14)

  let invalid_both = Ok(@fixings.mid_safe(0.0, 0.0)) catch {
    error => Err(error)
  }
  let invalid_ask = Ok(@fixings.mid_safe(1.0, 0.0)) catch {
    error => Err(error)
  }
  let invalid_bid = Ok(@fixings.mid_safe(0.0, 2.0)) catch {
    error => Err(error)
  }
  assert_true(invalid_both is Err(@base.QlError::Requirement(_)))
  assert_true(invalid_ask is Err(@base.QlError::Requirement(_)))
  assert_true(invalid_bid is Err(@base.QlError::Requirement(_)))
}

///|
test "prices.cpp::testIntervalPriceInspectors" {
  let price = @fixings.IntervalPrice::from_values(1.0, 2.0, 3.0, 4.0)

  assert_eq(price.open(), 1.0)
  assert_eq(price.value(@fixings.Open), 1.0)
  assert_eq(price.close(), 2.0)
  assert_eq(price.value(@fixings.Close), 2.0)
  assert_eq(price.high(), 3.0)
  assert_eq(price.value(@fixings.High), 3.0)
  assert_eq(price.low(), 4.0)
  assert_eq(price.value(@fixings.Low), 4.0)
}

///|
test "interval price updates do not alter stored historical values" {
  let date = @time.Date::new(2024, 1, 2)
  let original = @fixings.IntervalPrice::from_values(100.0, 102.0, 103.0, 99.0)
  let history : @fixings.TimeSeries[@fixings.IntervalPrice] = @fixings.TimeSeries::new()
  history.set(date, original)

  let updated = original.set_value(101.0, @fixings.Open)

  assert_eq(history.get(date).open(), 100.0)
  assert_eq(updated.open(), 101.0)
}

///|
test "prices.cpp::testIntervalPriceModifiers" {
  let mut price = @fixings.IntervalPrice::from_values(1.0, 2.0, 3.0, 4.0)

  price = price.set_value(11.0, @fixings.Open)
  assert_interval_price_equal(
    price,
    @fixings.IntervalPrice::from_values(11.0, 2.0, 3.0, 4.0),
  )

  price = price.set_value(12.0, @fixings.Close)
  assert_interval_price_equal(
    price,
    @fixings.IntervalPrice::from_values(11.0, 12.0, 3.0, 4.0),
  )

  price = price.set_value(13.0, @fixings.High)
  assert_interval_price_equal(
    price,
    @fixings.IntervalPrice::from_values(11.0, 12.0, 13.0, 4.0),
  )

  price = price.set_value(14.0, @fixings.Low)
  assert_interval_price_equal(
    price,
    @fixings.IntervalPrice::from_values(11.0, 12.0, 13.0, 14.0),
  )

  price = price.set_values(21.0, 22.0, 23.0, 24.0)
  assert_interval_price_equal(
    price,
    @fixings.IntervalPrice::from_values(21.0, 22.0, 23.0, 24.0),
  )
}

///|
test "prices.cpp::testIntervalPriceMakeSeries" {
  let price_series = create_interval_price_series()

  assert_eq(price_series.size(), 3)
  assert_interval_price_equal(
    price_series[@time.Date::new(2001, 1, 1)],
    @fixings.IntervalPrice::from_values(11.0, 21.0, 31.0, 41.0),
  )
  assert_interval_price_equal(
    price_series[@time.Date::new(2002, 2, 2)],
    @fixings.IntervalPrice::from_values(12.0, 22.0, 32.0, 42.0),
  )
  assert_interval_price_equal(
    price_series[@time.Date::new(2003, 3, 3)],
    @fixings.IntervalPrice::from_values(13.0, 23.0, 33.0, 43.0),
  )
}

///|
test "prices.cpp::testIntervalPriceExtractComponent" {
  let open_series = @fixings.IntervalPrice::extract_component(
    create_interval_price_series(),
    @fixings.Open,
  )
  let close_series = @fixings.IntervalPrice::extract_component(
    create_interval_price_series(),
    @fixings.Close,
  )
  let high_series = @fixings.IntervalPrice::extract_component(
    create_interval_price_series(),
    @fixings.High,
  )
  let low_series = @fixings.IntervalPrice::extract_component(
    create_interval_price_series(),
    @fixings.Low,
  )

  assert_eq(open_series.size(), 3)
  assert_eq(close_series.size(), 3)
  assert_eq(high_series.size(), 3)
  assert_eq(low_series.size(), 3)

  let expected_dates = [
    @time.Date::new(2001, 1, 1),
    @time.Date::new(2002, 2, 2),
    @time.Date::new(2003, 3, 3),
  ]
  let expected_prices = [
    @fixings.IntervalPrice::from_values(11.0, 21.0, 31.0, 41.0),
    @fixings.IntervalPrice::from_values(12.0, 22.0, 32.0, 42.0),
    @fixings.IntervalPrice::from_values(13.0, 23.0, 33.0, 43.0),
  ]
  let open_entries = open_series.iter().collect()
  let close_entries = close_series.iter().collect()
  let high_entries = high_series.iter().collect()
  let low_entries = low_series.iter().collect()

  for i in 0..<expected_dates.length() {
    assert_eq(open_entries[i].0, expected_dates[i])
    assert_eq(close_entries[i].0, expected_dates[i])
    assert_eq(high_entries[i].0, expected_dates[i])
    assert_eq(low_entries[i].0, expected_dates[i])
    assert_interval_price_equal(
      expected_prices[i],
      @fixings.IntervalPrice::from_values(
        open_entries[i].1,
        close_entries[i].1,
        high_entries[i].1,
        low_entries[i].1,
      ),
    )
  }
}
