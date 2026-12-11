// Ported from QuantLib v1.44 test-suite/overnightindexedcoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 StatPro Italia srl

///|
priv struct BlackONPricerVars {
  today : @time.Date
  day_counter : @time.DayCounter
  sofr : @indexes.OvernightIndex
  vol : @observe.Handle[&@optionlet.OptionletVolatilityStructure]
}

///|
fn black_overnight_test_vol(
  today : @time.Date,
  day_counter : @time.DayCounter,
  vol : Double,
) -> &@optionlet.OptionletVolatilityStructure raise @base.QlError {
  @optionlet.ConstantOptionletVolatility::with_reference_date_quote(
    today,
    @time.Calendar::new(implementation=Some(@calendars.TARGET::new())),
    @time.Following,
    @quotes.make_quote_handle(vol),
    day_counter,
  )
}

///|
fn BlackONPricerVars::new() -> Self raise @base.QlError {
  let today = @time.Date::new(2025, 7, 1)
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  @observe.Settings::set(evaluation_date=Some(today))
  let forecast : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  forecast.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.04, day_counter)),
  )
  let sofr = @ibor.Sofr::new(forwarding=forecast).as_overnight_index()
  let vol = @observe.Handle::new(surface => @observe.Observable::node(surface))
  vol.link_to(Some(black_overnight_test_vol(today, day_counter, 0.1)))
  { today, day_counter, sofr, vol, }
}

///|
fn black_overnight_vanilla_pricer(
  averaging : @core.RateAveraging,
) -> &@coupons_swaps.FloatingRateCouponPricer raise @base.QlError {
  match averaging {
    @core.Compound =>
      @coupons_swaps.CompoundingOvernightIndexedCouponPricer::new()
      as &@coupons_swaps.FloatingRateCouponPricer
    @core.Simple =>
      @coupons_swaps.ArithmeticAveragedOvernightIndexedCouponPricer::new()
      as &@coupons_swaps.FloatingRateCouponPricer
  }
}

///|
fn black_overnight_test_pricer(
  averaging : @core.RateAveraging,
  volatility? : @observe.Handle[&@optionlet.OptionletVolatilityStructure],
) -> &@coupons_swaps.OvernightIndexedCouponPricer raise @base.QlError {
  match averaging {
    @core.Compound =>
      @pricers.BlackCompoundingOvernightIndexedCouponPricer::new(volatility?)
      as &@coupons_swaps.OvernightIndexedCouponPricer
    @core.Simple =>
      @pricers.BlackAveragingOvernightIndexedCouponPricer::new(volatility?)
      as &@coupons_swaps.OvernightIndexedCouponPricer
  }
}

///|
fn BlackONPricerVars::make_base_coupon(
  self : Self,
  start : @time.Date,
  end : @time.Date,
  averaging : @core.RateAveraging,
) -> @coupons_swaps.OvernightIndexedCoupon raise @base.QlError {
  let coupon = @coupons_swaps.OvernightIndexedCoupon::new(
    end,
    1000000.0,
    start,
    end,
    self.sofr,
    day_counter=self.day_counter,
    averaging_method=averaging,
    rounding_precision=None,
  )
  @coupons_swaps.FloatingRateCoupon::setPricer(
    coupon,
    black_overnight_vanilla_pricer(averaging),
  )
  coupon
}

///|
fn BlackONPricerVars::make_coupon(
  self : Self,
  start : @time.Date,
  end : @time.Date,
  averaging : @core.RateAveraging,
  cap~ : Double = @base.null(),
  floor~ : Double = @base.null(),
) -> @coupons_swaps.CappedFlooredOvernightIndexedCoupon raise @base.QlError {
  let underlying = self.make_base_coupon(start, end, averaging)
  @coupons_swaps.CappedFlooredOvernightIndexedCoupon::new(
    underlying,
    cap~,
    floor~,
  )
}

///|
fn black_overnight_check_cap_floor(
  averaging : @core.RateAveraging,
  expected_cap : Double,
  expected_floor : Double,
  expected_collar : Double,
) -> Unit raise {
  @observe.with_saved_settings(() => {
    let vars = BlackONPricerVars::new()
    let start = @time.Date::new(2035, 7, 1)
    let end = @time.Date::new(2035, 10, 1)
    let vanilla = vars.make_base_coupon(start, end, averaging)
    let expected_vanilla = @coupons_swaps.FloatingRateCoupon::rate(vanilla)
    let pricer = black_overnight_test_pricer(averaging, volatility=vars.vol)
    @coupons_swaps.FloatingRateCoupon::setPricer(vanilla, pricer)
    let rate = @coupons_swaps.FloatingRateCoupon::rate(vanilla)
    @testkit.assert_golden(rate, expected_vanilla, atol=1.0e-8, rtol=0.0)

    let cap = 0.045
    let capped = vars.make_coupon(start, end, averaging, cap~)
    @coupons_swaps.FloatingRateCoupon::setPricer(capped, pricer)
    let rate = @coupons_swaps.FloatingRateCoupon::rate(capped)
    assert_true(rate <= cap + 1.0e-8)
    @testkit.assert_golden(rate, expected_cap, atol=1.0e-8, rtol=0.0)

    let floor = 0.035
    let floored = vars.make_coupon(start, end, averaging, floor~)
    @coupons_swaps.FloatingRateCoupon::setPricer(floored, pricer)
    if averaging == @core.Compound {
      assert_false(@observe.LazyObjectBehavior::is_calculated(floored))
    }
    let rate = @coupons_swaps.FloatingRateCoupon::rate(floored)
    assert_true(rate >= floor - 1.0e-8)
    @testkit.assert_golden(rate, expected_floor, atol=1.0e-8, rtol=0.0)

    let collar = vars.make_coupon(start, end, averaging, cap~, floor~)
    @coupons_swaps.FloatingRateCoupon::setPricer(collar, pricer)
    let rate = @coupons_swaps.FloatingRateCoupon::rate(collar)
    assert_true(rate <= cap + 1.0e-8 && rate >= floor - 1.0e-8)
    @testkit.assert_golden(rate, expected_collar, atol=1.0e-8, rtol=0.0)
  })
}

///|
test "overnightindexedcoupon.cpp::testBlackOvernightIndexedCouponPricerCapletFloorlet" {
  black_overnight_check_cap_floor(
    @core.Compound,
    0.036862168,
    0.04281620,
    0.039473179,
  )
}

///|
test "overnightindexedcoupon.cpp::testBlackAverageONIndexedCouponPricerCapletFloorlet" {
  black_overnight_check_cap_floor(
    @core.Simple,
    0.036745802,
    0.042671405,
    0.039412858,
  )
}

///|
fn black_overnight_check_no_vol(averaging : @core.RateAveraging) -> Unit raise {
  @observe.with_saved_settings(() => {
    let vars = BlackONPricerVars::new()
    vars.vol.link_to(
      Some(black_overnight_test_vol(vars.today, vars.day_counter, 0.0)),
    )
    let start = @time.Date::new(2035, 7, 1)
    let end = @time.Date::new(2035, 10, 1)
    let collar = vars.make_coupon(start, end, averaging, cap=0.045, floor=0.035)
    let pricer = black_overnight_test_pricer(averaging, volatility=vars.vol)
    @coupons_swaps.FloatingRateCoupon::setPricer(collar, pricer)
    let black_rate = @coupons_swaps.FloatingRateCoupon::rate(collar)

    let vanilla = vars.make_base_coupon(start, end, averaging)
    @coupons_swaps.FloatingRateCoupon::setPricer(
      vanilla,
      black_overnight_vanilla_pricer(averaging),
    )
    let vanilla_rate = @coupons_swaps.FloatingRateCoupon::rate(vanilla)
    @testkit.assert_golden(black_rate, vanilla_rate, atol=1.0e-10, rtol=0.0)

    @coupons_swaps.FloatingRateCoupon::setPricer(vanilla, pricer)
    let vanilla_rate = @coupons_swaps.FloatingRateCoupon::rate(vanilla)
    @testkit.assert_golden(black_rate, vanilla_rate, atol=1.0e-10, rtol=0.0)
  })
}

///|
test "overnightindexedcoupon.cpp::testBlackONPricerConsistencyWithNoVol" {
  black_overnight_check_no_vol(@core.Compound)
}

///|
test "overnightindexedcoupon.cpp::testBlackONAveragingPricerConsistencyWithNoVol" {
  black_overnight_check_no_vol(@core.Simple)
}

///|
test "daily Black overnight caplets and floorlets use fixed daily rates" {
  @observe.with_saved_settings(() => {
    let vars = BlackONPricerVars::new()
    let first = @time.Date::new(2025, 7, 7)
    let second = @time.Date::new(2025, 7, 8)
    let end = @time.Date::new(2025, 7, 9)
    @observe.Settings::set(evaluation_date=Some(end))
    let sofr = vars.sofr
    let manager = @curvebase.IndexManager::instance()
    let name = @curvebase.Index::name(sofr)
    let original = if manager.has_history(name) {
      Some(@curvebase.Index::time_series(sofr))
    } else {
      None
    }
    defer (match original {
      Some(history) => manager.set_history(name, history)
      None => @curvebase.Index::clear_fixings(sofr)
    })
    @curvebase.Index::add_fixings_from_arrays(
      sofr,
      [first, second],
      [0.01, 0.06],
      force_overwrite=true,
    )
    for averaging in [@core.Compound, @core.Simple] {
      let coupon = vars.make_base_coupon(first, end, averaging)
      let pricer = black_overnight_test_pricer(averaging)
      @coupons_swaps.FloatingRateCouponPricer::initialize(pricer, coupon)

      let caplet = pricer.caplet_rate_for(0.03, true)
      let floorlet = pricer.floorlet_rate_for(0.02, true)
      let (expected_caplet, expected_floorlet) = match averaging {
        @core.Compound =>
          ((1.0 + 0.01 / 360.0) * 0.03 / 2.0, (1.0 + 0.06 / 360.0) * 0.01 / 2.0)
        @core.Simple => (0.015, 0.005)
      }
      @testkit.assert_golden(caplet, expected_caplet, atol=1.0e-12, rtol=0.0)
      @testkit.assert_golden(
        floorlet,
        expected_floorlet,
        atol=1.0e-12,
        rtol=0.0,
      )
      assert_true(@base.is_null(pricer.effectiveCapletVolatility()))
      assert_true(@base.is_null(pricer.effectiveFloorletVolatility()))
      let swaplet = @coupons_swaps.FloatingRateCouponPricer::swapletRate(pricer)
      let global_caplet = @coupons_swaps.FloatingRateCouponPricer::capletRate(
        pricer, 0.03,
      )
      @testkit.assert_golden(
        global_caplet,
        swaplet - 0.03,
        atol=1.0e-12,
        rtol=0.0,
      )
    }
  })
}

///|
test "daily Black overnight caplets use the midpoint normal volatility after relinking" {
  @observe.with_saved_settings(() => {
    let vars = BlackONPricerVars::new()
    let start = @time.Date::new(2025, 7, 7)
    let end = @time.Date::new(2025, 7, 9)
    for averaging in [@core.Compound, @core.Simple] {
      let coupon = vars.make_base_coupon(start, end, averaging)
      let pricer = black_overnight_test_pricer(averaging)
      let handle = @observe.Handle::new(surface => {
        @observe.Observable::node(surface)
      })
      pricer.setCapletVolatility(handle)
      @coupons_swaps.FloatingRateCouponPricer::initialize(pricer, coupon)
      let node = @observe.Observable::node(pricer)
      let before = node.verify()
      handle.link_to(
        Some(
          @optionlet.ConstantOptionletVolatility::with_reference_date(
            vars.today,
            @time.Calendar::new(implementation=Some(@calendars.TARGET::new())),
            @time.Following,
            0.01,
            vars.day_counter,
            volatility_type=@volatility.Normal,
          ),
        ),
      )
      assert_true(node.verify() > before)

      let daily_option = 0.01 * (7.0 / 360.0).sqrt() / @base.M_TWOPI.sqrt()
      let expected_caplet = match averaging {
        @core.Compound =>
          daily_option * (1.0 + (0.04 - daily_option / 2.0) / 360.0)
        @core.Simple => daily_option
      }
      @testkit.assert_golden(
        pricer.caplet_rate_for(0.04, true),
        expected_caplet,
        atol=1.0e-12,
        rtol=0.0,
      )
      @testkit.assert_golden(
        pricer.effectiveCapletVolatility(),
        0.01,
        atol=1.0e-12,
        rtol=0.0,
      )
      assert_true(@base.is_null(pricer.effectiveFloorletVolatility()))

      pricer.setEffectiveVolatilityInput(true)
      let result = Ok(pricer.caplet_rate_for(0.04, true)) catch {
        error => Err(error)
      }
      assert_true(result is Err(@base.QlError::Requirement(_)))
    }
  })
}
