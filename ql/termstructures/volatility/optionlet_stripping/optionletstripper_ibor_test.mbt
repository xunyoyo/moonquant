// Ported from QuantLib v1.44 test-suite/optionletstripper.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Ferdinando Ametrano
// Copyright (C) 2007, 2008 Laurent Hoffmann
// Copyright (C) 2015, 2016 Michael von den Driesch
// Copyright (C) 2026 Kyrylo Protsenko

///|
const STRIPPING_TOLERANCE : Double = 2.5e-8

///|
fn check_ibor_stripping_prices(
  market : StrippingMarket,
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  displacement~ : Double = 0.0,
  payment_lag~ : UInt32 = 0U,
  discount? : @observe.Handle[&@yield.YieldTermStructure],
) -> Unit raise {
  let index = stripping_ibor(market)
  let stripper = @optionlet_stripping.OptionletStripper1::new(
    market.surface,
    index,
    accuracy=1.0e-6,
    max_iterations=100U,
    discount?,
    volatility_type~,
    displacement~,
    dont_throw=displacement != 0.0,
    payment_lag~,
  )
  let vol = stripping_adapter(stripper)
  let engine : &@capfloor_engine.CapFloorEngine = match volatility_type {
    Normal =>
      @capfloor_engine.BachelierCapFloorEngine::new(market.discount, vol)
      as &@capfloor_engine.CapFloorEngine
    ShiftedLognormal =>
      @capfloor_engine.BlackCapFloorEngine::new(market.discount, vol)
      as &@capfloor_engine.CapFloorEngine
  }
  for i in 0..<market.tenors.length() {
    let tenor = market.tenors[i]
    let leg = if payment_lag != 0U {
      stripping_ibor_leg(
        market.today,
        index,
        tenor,
        payment_lag.reinterpret_as_int(),
      )
    } else {
      []
    }
    for j in 0..<market.strikes.length() {
      let strike = market.strikes[j]
      let actual_cap = if payment_lag != 0U {
        @capfloor_engine.CapFloor::with_strikes(Cap, leg, [strike])
      } else {
        @builders.MakeCapFloor::new(Cap, tenor, index)
        .with_strike(strike)
        .build()
      }
      let actual = stripping_price(actual_cap, engine)
      let vol = market.vols[(i, j)]
      let constant : &@capfloor_engine.CapFloorEngine = match volatility_type {
        Normal =>
          @capfloor_engine.BachelierCapFloorEngine::with_volatility(
            market.discount,
            vol,
          )
          as &@capfloor_engine.CapFloorEngine
        ShiftedLognormal =>
          @capfloor_engine.BlackCapFloorEngine::with_volatility(
            market.discount,
            vol,
            day_counter=market.day_counter,
            displacement~,
          )
          as &@capfloor_engine.CapFloorEngine
      }
      let expected_cap = if payment_lag != 0U {
        @capfloor_engine.CapFloor::with_strikes(Cap, leg, [strike])
      } else {
        actual_cap
      }
      @testkit.assert_golden(
        actual,
        stripping_price(expected_cap, constant),
        atol=STRIPPING_TOLERANCE,
        rtol=0.0,
      )
    }
  }
}

///|
test "optionletstripper.cpp::testFlatTermVolatilityStripping1" {
  @testkit.with_saved_settings(() => {
    check_ibor_stripping_prices(
      stripping_market(true, @time.Date::new(2013, 10, 28)),
    )
  })
}

///|
test "optionletstripper.cpp::testTermVolatilityStripping1" {
  @testkit.with_saved_settings(() => {
    check_ibor_stripping_prices(
      stripping_market(false, @time.Date::new(2013, 10, 28)),
    )
  })
}

///|
test "optionletstripper.cpp::testTermVolatilityStrippingNormalVol" {
  @testkit.with_saved_settings(() => {
    let market = stripping_real_market()
    check_ibor_stripping_prices(
      market,
      volatility_type=@volatility.Normal,
      discount=market.discount,
    )
  })
}

///|
test "optionletstripper.cpp::testTermVolatilityStrippingShiftedLogNormalVol" {
  @testkit.with_saved_settings(() => {
    let market = stripping_real_market()
    check_ibor_stripping_prices(
      market,
      displacement=0.03,
      discount=market.discount,
    )
  })
}

///|
test "optionletstripper.cpp::testFlatTermVolatilityStripping1IborPaymentLag" {
  @testkit.with_saved_settings(() => {
    check_ibor_stripping_prices(
      stripping_market(true, @time.Date::new(2013, 10, 28)),
      payment_lag=2U,
    )
  })
}

///|
test "optionletstripper.cpp::testTermVolatilityStripping1IborPaymentLag" {
  @testkit.with_saved_settings(() => {
    check_ibor_stripping_prices(
      stripping_market(false, @time.Date::new(2013, 10, 28)),
      payment_lag=2U,
    )
  })
}

///|
test "optionletstripper.cpp::testSwitchStrike" {
  @testkit.with_saved_settings(() => {
    let at_par = @coupons.usingAtParCoupons()
    let market = stripping_market(false, @time.Date::new(2013, 10, 28))
    let forwarding = stripping_yield_handle(
      stripping_flat_curve(market.calendar, market.day_counter, 0.03),
    )
    let index = @ibor.Euribor6M::new(forwarding~).as_ibor_index()
    let stripper = @optionlet_stripping.OptionletStripper1::new(
      market.surface,
      index,
      accuracy=1.0e-6,
    )
    let expected = if at_par { 0.02981223 } else { 0.02981258 }
    @testkit.assert_golden(
      stripper.switchStrike(),
      expected,
      atol=STRIPPING_TOLERANCE,
      rtol=0.0,
    )
    let new_curve : &@yield.YieldTermStructure = stripping_flat_curve(
      market.calendar,
      market.day_counter,
      0.05,
    )
    forwarding.link_to(Some(new_curve))
    let expected = if at_par { 0.0499371 } else { 0.0499381 }
    @testkit.assert_golden(
      stripper.switchStrike(),
      expected,
      atol=STRIPPING_TOLERANCE,
      rtol=0.0,
    )
  })
}
