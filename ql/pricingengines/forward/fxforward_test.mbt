// Ported from QuantLib v1.44 test-suite/fxforward.cpp.

///|
priv struct FxForwardTestMarket {
  today : @time.Date
  maturity : @time.Date
  usd : @currency.Currency
  sgd : @currency.Currency
  usd_curve : @observe.Handle[&@yield.YieldTermStructure]
  sgd_curve : @observe.Handle[&@yield.YieldTermStructure]
  spot : @observe.Handle[&@quotes.Quote]
}

///|
fn make_fxforward_test_market() -> FxForwardTestMarket raise @base.QlError {
  let today = @time.Date::new(2024, 3, 15)
  let maturity = @time.Date::new(2024, 9, 15)
  @observe.Settings::set(evaluation_date=Some(today))
  let usd = @currency.Currency::new(
    "U.S. dollar",
    "USD",
    840,
    "$",
    "¢",
    100,
    @special.Rounding::new(),
  )
  let sgd = @currency.Currency::new(
    "Singapore dollar",
    "SGD",
    702,
    "S$",
    "¢",
    100,
    @special.Rounding::new(),
  )
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let usd_value : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.05, dc,
  )
  let sgd_value : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.035, dc,
  )
  let usd_curve = @observe.Handle::new(fn(curve : &@yield.YieldTermStructure) {
    @observe.Observable::node(curve)
  })
  usd_curve.link_to(Some(usd_value))
  let sgd_curve = @observe.Handle::new(fn(curve : &@yield.YieldTermStructure) {
    @observe.Observable::node(curve)
  })
  sgd_curve.link_to(Some(sgd_value))
  let spot_value : &@quotes.Quote = @quotes.SimpleQuote::new(Some(1.35))
  let spot = @observe.Handle::new(fn(quote : &@quotes.Quote) {
    @observe.Observable::node(quote)
  })
  spot.link_to(Some(spot_value))
  { today, maturity, usd, sgd, usd_curve, sgd_curve, spot, }
}

///|
fn fxforward_test_engine(
  market : FxForwardTestMarket,
) -> DiscountingFxForwardEngine raise @base.QlError {
  @forward.DiscountingFxForwardEngine::new(
    market.usd_curve,
    market.sgd_curve,
    market.spot,
  )
}

///|
fn fxforward_test_npv(forward : @forwards.FxForward) -> Double raise {
  @valuation.Instrument::npv(forward)
}

///|
fn fxforward_test_is_expired(forward : @forwards.FxForward) -> Bool raise {
  @valuation.Instrument::is_expired(forward)
}

///|
fn fxforward_test_additional_results(
  forward : @forwards.FxForward,
) -> @sorted_map.SortedMap[String, @valuation.AdditionalResult] raise {
  @valuation.Instrument::additional_results(forward)
}

///|
test "fxforward.cpp::testFxForwardConstruction" {
  @observe.with_saved_settings(fn() raise {
    let m = make_fxforward_test_market()
    let f = @forwards.FxForward::new(
      1000000.0,
      m.usd,
      1350000.0,
      m.sgd,
      m.maturity,
      true,
    )
    assert_eq(f.source_nominal(), 1000000.0)
    assert_eq(f.target_nominal(), 1350000.0)
    assert_true(f.source_currency() == m.usd)
    assert_true(f.target_currency() == m.sgd)
    assert_eq(f.maturity_date(), m.maturity)
    assert_true(f.pay_source_currency())
    assert_false(fxforward_test_is_expired(f))
  })
}

///|
test "fxforward.cpp::testFxForwardConstructionWithRate" {
  @observe.with_saved_settings(fn() raise {
    let m = make_fxforward_test_market()
    let f = @forwards.FxForward::with_forward_rate(
      1000000.0,
      m.usd,
      m.sgd,
      1.36,
      m.maturity,
      true,
    )
    assert_eq(f.source_nominal(), 1000000.0)
    @testkit.assert_close_percent(f.target_nominal(), 1360000.0, 1.0e-4)
    assert_true(f.source_currency() == m.usd)
    assert_true(f.target_currency() == m.sgd)
  })
}

///|
test "fxforward.cpp::testContractedForwardRate" {
  @observe.with_saved_settings(fn() raise {
    let m = make_fxforward_test_market()
    let explicit = @forwards.FxForward::new(
      1000000.0,
      m.usd,
      1350000.0,
      m.sgd,
      m.maturity,
      true,
    )
    @testkit.assert_close_fraction(explicit.forward_rate(), 1.35, 1.0e-10)
    let contracted = @forwards.FxForward::with_forward_rate(
      1000000.0,
      m.usd,
      m.sgd,
      1.36,
      m.maturity,
      true,
    )
    @testkit.assert_close_fraction(contracted.forward_rate(), 1.36, 1.0e-10)
    explicit.set_pricing_engine(fxforward_test_engine(m))
    assert_true(explicit.forward_rate() != explicit.fair_forward_rate())
  })
}

///|
test "fxforward.cpp::testFxForwardExpiry" {
  @observe.with_saved_settings(fn() raise {
    let m = make_fxforward_test_market()
    let expired = @forwards.FxForward::new(
      1000000.0,
      m.usd,
      1350000.0,
      m.sgd,
      m.today.sub_days(1),
      true,
    )
    assert_true(fxforward_test_is_expired(expired))
  })
}

///|
test "fxforward.cpp::testDiscountingFxForwardEngine" {
  @observe.with_saved_settings(fn() raise {
    let m = make_fxforward_test_market()
    let f = @forwards.FxForward::new(
      1000000.0,
      m.usd,
      1350000.0,
      m.sgd,
      m.maturity,
      true,
    )
    f.set_pricing_engine(fxforward_test_engine(m))
    assert_true(!@base.is_null(fxforward_test_npv(f)))
    assert_true(f.fair_forward_rate() > 0.0)
  })
}

///|
test "fxforward.cpp::testFairForwardRate" {
  @observe.with_saved_settings(fn() raise {
    let m = make_fxforward_test_market()
    let f = @forwards.FxForward::new(
      1000000.0,
      m.usd,
      1350000.0,
      m.sgd,
      m.maturity,
      true,
    )
    f.set_pricing_engine(fxforward_test_engine(m))
    let settlement = f.settlement_date()
    let expected = m.spot.get().value() *
      (
        m.usd_curve.get().discount(m.maturity) /
        m.usd_curve.get().discount(settlement)
      ) /
      (
        m.sgd_curve.get().discount(m.maturity) /
        m.sgd_curve.get().discount(settlement)
      )
    @testkit.assert_close_percent(f.fair_forward_rate(), expected, 1.0e-4)
    let atm = @forwards.FxForward::with_forward_rate(
      1000000.0,
      m.usd,
      m.sgd,
      f.fair_forward_rate(),
      m.maturity,
      true,
    )
    atm.set_pricing_engine(fxforward_test_engine(m))
    assert_true(fxforward_test_npv(atm).abs() <= 1.0e-4)
  })
}

///|
test "fxforward.cpp::testAtTheMoney" {
  @observe.with_saved_settings(fn() raise {
    let m = make_fxforward_test_market()
    let temp = @forwards.FxForward::new(
      1000000.0,
      m.usd,
      1000000.0,
      m.sgd,
      m.maturity,
      true,
    )
    let settlement = temp.settlement_date()
    let source_df = m.usd_curve.get().discount(m.maturity) /
      m.usd_curve.get().discount(settlement)
    let target_df = m.sgd_curve.get().discount(m.maturity) /
      m.sgd_curve.get().discount(settlement)
    let target = 1000000.0 * source_df * m.spot.get().value() / target_df
    let f = @forwards.FxForward::new(
      1000000.0,
      m.usd,
      target,
      m.sgd,
      m.maturity,
      true,
    )
    f.set_pricing_engine(fxforward_test_engine(m))
    assert_true(fxforward_test_npv(f).abs() <= 1.0e-4)
  })
}

///|
test "fxforward.cpp::testPositionDirection" {
  @observe.with_saved_settings(fn() raise {
    let m = make_fxforward_test_market()
    let long = @forwards.FxForward::new(
      1000000.0,
      m.usd,
      1350000.0,
      m.sgd,
      m.maturity,
      false,
    )
    let short = @forwards.FxForward::new(
      1000000.0,
      m.usd,
      1350000.0,
      m.sgd,
      m.maturity,
      true,
    )
    let engine = fxforward_test_engine(m)
    long.set_pricing_engine(engine)
    short.set_pricing_engine(engine)
    @testkit.assert_close_percent(
      fxforward_test_npv(long),
      -fxforward_test_npv(short),
      1.0e-4,
    )
  })
}

///|
test "fxforward.cpp::testIRCurveSensitivity" {
  @observe.with_saved_settings(fn() raise {
    let m = make_fxforward_test_market()
    let f = @forwards.FxForward::new(
      1000000.0,
      m.usd,
      1350000.0,
      m.sgd,
      m.maturity,
      true,
    )
    f.set_pricing_engine(fxforward_test_engine(m))
    let base = fxforward_test_npv(f)
    let usd_up : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      m.today,
      0.051,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    m.usd_curve.link_to(Some(usd_up))
    let usd_up_npv = fxforward_test_npv(f)
    let usd_base : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      m.today,
      0.05,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let sgd_up : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      m.today,
      0.036,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    m.usd_curve.link_to(Some(usd_base))
    m.sgd_curve.link_to(Some(sgd_up))
    assert_true(usd_up_npv > base)
    assert_true(fxforward_test_npv(f) < base)
  })
}

///|
test "fxforward.cpp::testSpotFxSensitivity" {
  @observe.with_saved_settings(fn() raise {
    let m = make_fxforward_test_market()
    let f = @forwards.FxForward::new(
      1000000.0,
      m.usd,
      1350000.0,
      m.sgd,
      m.maturity,
      true,
    )
    f.set_pricing_engine(fxforward_test_engine(m))
    let base = fxforward_test_npv(f)
    let up : &@quotes.Quote = @quotes.SimpleQuote::new(Some(1.40))
    m.spot.link_to(Some(up))
    let up_npv = fxforward_test_npv(f)
    let down : &@quotes.Quote = @quotes.SimpleQuote::new(Some(1.30))
    m.spot.link_to(Some(down))
    assert_true(up_npv < base)
    assert_true(fxforward_test_npv(f) > base)
  })
}

///|
test "fxforward.cpp::testAdditionalResults" {
  @observe.with_saved_settings(fn() raise {
    let m = make_fxforward_test_market()
    let f = @forwards.FxForward::new(
      1000000.0,
      m.usd,
      1350000.0,
      m.sgd,
      m.maturity,
      true,
    )
    f.set_pricing_engine(fxforward_test_engine(m))
    ignore(fxforward_test_npv(f))
    let additional = fxforward_test_additional_results(f)
    match additional.get("spotFx") {
      Some(@valuation.AdditionalResult::Real(value)) =>
        @testkit.assert_close_percent(value, 1.35, 1.0e-4)
      _ => fail("spotFx additional result missing")
    }
    match additional.get("sourceCurrencyDiscountFactor") {
      Some(@valuation.AdditionalResult::Real(value)) =>
        assert_true(value > 0.0 && value < 1.0)
      _ => fail("source discount factor missing")
    }
    match additional.get("targetCurrencyDiscountFactor") {
      Some(@valuation.AdditionalResult::Real(value)) =>
        assert_true(value > 0.0 && value < 1.0)
      _ => fail("target discount factor missing")
    }
  })
}

///|
test "fxforward.cpp::testSettlementDays" {
  @observe.with_saved_settings(fn() raise {
    let m = make_fxforward_test_market()
    let overnight = @forwards.FxForward::new(
      1000000.0,
      m.usd,
      1350000.0,
      m.sgd,
      m.maturity,
      true,
      settlement_days=0,
    )
    assert_eq(overnight.settlement_days(), 0)
    assert_eq(overnight.settlement_date(), m.today)
    let tom_next = @forwards.FxForward::new(
      1000000.0,
      m.usd,
      1350000.0,
      m.sgd,
      m.maturity,
      true,
      settlement_days=1,
    )
    assert_eq(tom_next.settlement_days(), 1)
    assert_eq(tom_next.settlement_date(), m.today.add_days(1))
    let spot = @forwards.FxForward::new(
      1000000.0,
      m.usd,
      1350000.0,
      m.sgd,
      m.maturity,
      true,
    )
    assert_eq(spot.settlement_days(), 2)
    assert_eq(spot.settlement_date(), m.today.add_days(2))
  })
}

///|
test "fxforward.cpp::testSettlementDaysWithCalendar" {
  @observe.with_saved_settings(fn() raise {
    let m = make_fxforward_test_market()
    let friday = @time.Date::new(2024, 3, 15)
    @observe.Settings::set(evaluation_date=Some(friday))
    let calendar = @calendars.TARGET::new()
    let calendar_interface : @time.Calendar = @time.Calendar::new(
      implementation=Some(calendar),
    )
    let f = @forwards.FxForward::new(
      1000000.0,
      m.usd,
      1350000.0,
      m.sgd,
      m.maturity,
      true,
      settlement_days=2,
      payment_calendar=calendar_interface,
    )
    assert_eq(
      f.settlement_date(),
      @time.Calendar::advance(calendar_interface, friday, 2, @time.Days),
    )
  })
}
