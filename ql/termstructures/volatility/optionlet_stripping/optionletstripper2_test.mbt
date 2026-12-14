// Ported from QuantLib v1.44 test-suite/optionletstripper.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Ferdinando Ametrano
// Copyright (C) 2007, 2008 Laurent Hoffmann
// Copyright (C) 2015, 2016 Michael von den Driesch
// Copyright (C) 2026 Kyrylo Protsenko

///|
fn stripping_test_atm_curve(
  market : StrippingMarket,
  flat : Bool,
  settlement_days~ : Int32 = 0,
) -> @observe.Handle[@capfloor_vol.CapFloorTermVolCurve] raise @base.QlError {
  let vols = if flat {
    Array::make(market.tenors.length(), 0.18)
  } else {
    [
      0.090304, 0.12180, 0.13077, 0.14832, 0.15570, 0.15816, 0.15932, 0.16035, 0.15951,
      0.15855, 0.15754, 0.15459, 0.15163, 0.14575, 0.14175, 0.13889,
    ]
  }
  stripping_atm_curve(
    settlement_days,
    market.calendar,
    @time.Following,
    market.tenors,
    vols,
    market.day_counter,
  )
}

///|
fn check_ibor_stripping_consistency(
  flat : Bool,
  date : @time.Date,
) -> Unit raise {
  let market = stripping_market(flat, date)
  let index = stripping_ibor(market)
  let first = @optionlet_stripping.OptionletStripper1::new(
    market.surface,
    index,
    accuracy=1.0e-6,
  )
  let second = @optionlet_stripping.OptionletStripper2::new(
    first,
    stripping_test_atm_curve(market, flat),
  )
  let first_vol = stripping_adapter(first).get()
  let second_vol = stripping_adapter(second).get()
  for strike in market.strikes {
    for tenor in market.tenors {
      let before = @optionlet.OptionletVolatilityStructure::volatility_period(
        first_vol,
        tenor,
        strike,
        extrapolate=true,
      )
      let after = @optionlet.OptionletVolatilityStructure::volatility_period(
        second_vol,
        tenor,
        strike,
        extrapolate=true,
      )
      @testkit.assert_golden(before, after, atol=STRIPPING_TOLERANCE, rtol=0.0)
    }
  }
}

///|
test "optionletstripper.cpp::testFlatTermVolatilityStripping2" {
  @testkit.with_saved_settings(() => {
    check_ibor_stripping_consistency(true, @time.Date::new(2013, 10, 28))
  })
}

///|
test "optionletstripper.cpp::testTermVolatilityStripping2" {
  @testkit.with_saved_settings(() => {
    check_ibor_stripping_consistency(false, @time.Date::new(2015, 4, 30))
  })
}

///|
test "optionletstripper.cpp::testIborReferenceDateCompatibility" {
  @testkit.with_saved_settings(() => {
    let market = stripping_market(
      true,
      @time.Date::new(2013, 10, 28),
      settlement_days=2,
    )
    let index = stripping_ibor(market)
    let first = @optionlet_stripping.OptionletStripper1::new(
      market.surface,
      index,
      accuracy=1.0e-6,
    )
    let quote = @quotes.SimpleQuote::new(None)
    let legacy_engine = @capfloor_engine.BlackCapFloorEngine::with_quote(
      market.forwarding,
      @quotes.quote_handle(quote),
      day_counter=market.day_counter,
    )
    let prices = first.capFloorPrices()
    let index_tenor = @indexes.InterestRateIndex::tenor(index)
    let switch_strike = first.switchStrike()
    for i in 0..<prices.rows() {
      let tenor = index_tenor.multiply(i + 2)
      for j in 0..<market.strikes.length() {
        let strike = market.strikes[j]
        quote.set_value(
          @capfloor_vol.CapFloorTermVolatilityStructure::volatility_period(
            market.surface,
            tenor,
            strike,
            extrapolate=true,
          ),
        )
        let kind : @capfloor_engine.CapFloorType = if strike < switch_strike {
          Floor
        } else {
          Cap
        }
        let cap = @builders.MakeCapFloor::new(kind, tenor, index)
          .with_strike(strike)
          .build()
        assert_true(
          (prices[(i, j)] - stripping_price(cap, legacy_engine)).abs() < 1.0e-12,
        )
      }
    }
    let second = @optionlet_stripping.OptionletStripper2::new(
      first,
      stripping_test_atm_curve(market, true, settlement_days=2),
    )
    let strikes = second.atmCapFloorStrikes()
    let prices = second.atmCapFloorPrices()
    quote.set_value(0.18)
    for i in 0..<market.tenors.length() {
      let cap = @builders.MakeCapFloor::new(Cap, market.tenors[i], index)
        .with_strike(strikes[i])
        .build()
      assert_true(
        (prices[i] - stripping_price(cap, legacy_engine)).abs() < 1.0e-12,
      )
    }
  })
}

///|
test "optionletstripper.cpp::testTermVolatilityStripping2IborPaymentLag" {
  @testkit.with_saved_settings(() => {
    let market = stripping_market(true, @time.Date::new(2013, 10, 28))
    let index = stripping_ibor(market)
    let first = @optionlet_stripping.OptionletStripper1::new(
      market.surface,
      index,
      accuracy=1.0e-6,
      max_iterations=100U,
      payment_lag=2U,
    )
    let second = @optionlet_stripping.OptionletStripper2::new(
      first,
      stripping_test_atm_curve(market, true),
    )
    for spread in second.spreadsVol() {
      assert_true(spread.abs() < 1.0e-12)
    }
    let engine = @capfloor_engine.BlackCapFloorEngine::new(
      market.forwarding,
      stripping_adapter(second),
    )
    let strikes = second.atmCapFloorStrikes()
    let prices = second.atmCapFloorPrices()
    for i in 0..<market.tenors.length() {
      let leg = stripping_ibor_leg(market.today, index, market.tenors[i], 2)
      ignore(leg.remove(0))
      let cap = @capfloor_engine.CapFloor::with_strikes(Cap, leg, [strikes[i]])
      @testkit.assert_golden(
        stripping_price(cap, engine),
        prices[i],
        atol=STRIPPING_TOLERANCE,
        rtol=0.0,
      )
    }
  })
}

///|
test "optionletstripper.cpp::testTermVolatilityStripping2IborFrontStub" {
  @testkit.with_saved_settings(() => {
    let market = stripping_market(true, @time.Date::new(2013, 10, 28))
    let index = stripping_ibor(market)
    let first = @optionlet_stripping.OptionletStripper1::new(
      market.surface,
      index,
      accuracy=1.0e-6,
    )
    let tenors = [stripping_months(9), stripping_years(1)]
    let curve = stripping_atm_curve(
      0,
      market.calendar,
      @time.Following,
      tenors,
      [0.19, 0.19],
      market.day_counter,
    )
    let second = @optionlet_stripping.OptionletStripper2::new(first, curve)
    ignore(second.atmCapFloorPrices())
    for spread in second.spreadsVol() {
      assert_true(spread.is_finite())
    }
    let engine = @capfloor_engine.BlackCapFloorEngine::new(
      market.forwarding,
      stripping_adapter(second),
    )
    let strikes = second.atmCapFloorStrikes()
    let prices = second.atmCapFloorPrices()
    let cap = @builders.MakeCapFloor::new(Cap, tenors[0], index)
      .with_strike(strikes[0])
      .build()
    assert_true(
      (stripping_price(cap, engine) - prices[0]).abs() < STRIPPING_TOLERANCE,
    )
  })
}

///|
test "optionletstripper.cpp::testOptionletStripper2RejectsEmptyIborCap" {
  @testkit.with_saved_settings(() => {
    let market = stripping_market(true, @time.Date::new(2013, 10, 28))
    let first = @optionlet_stripping.OptionletStripper1::new(
      market.surface,
      stripping_ibor(market),
      accuracy=1.0e-6,
    )
    let curve = stripping_atm_curve(
      0,
      market.calendar,
      @time.Following,
      [stripping_months(6), stripping_years(1)],
      [0.18, 0.18],
      market.day_counter,
    )
    let second = @optionlet_stripping.OptionletStripper2::new(first, curve)
    let result = Ok(second.atmCapFloorPrices()) catch { error => Err(error) }
    assert_true(result is Err(@base.QlError::Requirement(_)))
  })
}

///|
test "optionletstripper.cpp::testOptionletStripper2ToleratesMismatchedReferenceDate" {
  @testkit.with_saved_settings(() => {
    let market = stripping_market(true, @time.Date::new(2013, 10, 28))
    let first = @optionlet_stripping.OptionletStripper1::new(
      market.surface,
      stripping_ibor(market),
      accuracy=1.0e-6,
    )
    let second = @optionlet_stripping.OptionletStripper2::new(
      first,
      stripping_test_atm_curve(market, true, settlement_days=2),
    )
    ignore(second.atmCapFloorPrices())
  })
}

///|
test "ATM quote updates rebuild second-stage rows and recover after a failed calibration" {
  @testkit.with_saved_settings(() => {
    let market = stripping_market(true, @time.Date::new(2013, 10, 28))
    let first = @optionlet_stripping.OptionletStripper1::new(
      market.surface,
      stripping_ibor(market),
      accuracy=1.0e-6,
    )
    let quote = @quotes.SimpleQuote::new(Some(0.17))
    let curve = @capfloor_vol.CapFloorTermVolCurve::with_settlement_days_handles(
      0,
      market.calendar,
      @time.Following,
      [stripping_years(1), stripping_years(2)],
      [@quotes.quote_handle(quote), @quotes.make_quote_handle(0.18)],
      day_counter=market.day_counter,
    )
    let handle = @observe.Handle::new(value => @observe.Observable::node(value))
    handle.link_to(Some(curve))
    let second = @optionlet_stripping.OptionletStripper2::new(first, handle)
    let source : &@optionlet_stripping.StrippedOptionletBase = first
    let adjusted : &@optionlet_stripping.StrippedOptionletBase = second
    let spreads = second.spreadsVol()
    @testkit.assert_golden(spreads[0], -0.01, atol=1.0e-6, rtol=0.0)
    spreads[0] = 0.0
    assert_true(second.spreadsVol()[0] < 0.0)
    let base_count = source.checked_optionlet_strikes(0).length()
    let adjusted_count = adjusted.checked_optionlet_strikes(0).length()
    assert_eq(adjusted_count, base_count + 2)

    quote.set_value(0.5)
    let result = Ok(second.spreadsVol()) catch { error => Err(error) }
    assert_true(result is Err(@base.QlError::Requirement(_)))
    quote.set_value(0.19)
    @testkit.assert_golden(second.spreadsVol()[0], 0.01, atol=1.0e-6, rtol=0.0)
    assert_eq(adjusted.checked_optionlet_strikes(0).length(), adjusted_count)
    assert_eq(source.checked_optionlet_strikes(0).length(), base_count)
  })
}
