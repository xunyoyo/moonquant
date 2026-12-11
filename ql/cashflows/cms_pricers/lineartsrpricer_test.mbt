///|
fn linear_tsr_test_curve(
  today : @time.Date,
  rate : Double,
  day_counter : @time.DayCounter,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let curve = @yield.FlatForward::with_rate(today, rate, day_counter)
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve as &@yield.YieldTermStructure))
  handle
}

///|
fn linear_tsr_test_index(
  forward : @observe.Handle[&@yield.YieldTermStructure],
  discount : @observe.Handle[&@yield.YieldTermStructure],
  day_counter : @time.DayCounter,
) -> @coupons_swaps.SwapIndexBase raise @base.QlError {
  let ibor = @ibor.Euribor6M::new(forwarding=forward).as_ibor_index()
  @coupons_swaps.SwapIndexBase::new(
    "Linear TSR fixture",
    @time.Period::new(5, @time.Years),
    2,
    @currencies.eur_currency(),
    @curvebase.Index::fixing_calendar(ibor),
    @time.Period::new(1, @time.Years),
    @time.ModifiedFollowing,
    day_counter,
    ibor,
    discounting=discount,
  )
}

///|
fn linear_tsr_test_volatility(
  today : @time.Date,
  index : &@coupons_swaps.SwapIndex,
  day_counter : @time.DayCounter,
  vol_type : @volatility.VolatilityType,
  volatility : Double,
  shift~ : Double = 0.0,
) -> @observe.Handle[&@swaption.SwaptionVolatilityStructure] raise @base.QlError {
  let surface = @swaption.ConstantSwaptionVolatility::with_reference_date(
    today,
    @indexes.InterestRateIndex::fixing_calendar(index),
    @time.ModifiedFollowing,
    volatility,
    day_counter,
    volatility_type=vol_type,
    shift~,
  )
  let handle = @observe.Handle::new(vol => @observe.Observable::node(vol))
  handle.link_to(Some(surface as &@swaption.SwaptionVolatilityStructure))
  handle
}

///|
test "LinearTsrPricer known fixing uses coupon discount and geared intrinsic values" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let forward = linear_tsr_test_curve(today, 0.03, day_counter)
    let discount = linear_tsr_test_curve(today, 0.02, day_counter)
    let coupon_discount = linear_tsr_test_curve(today, 0.04, day_counter)
    let index = linear_tsr_test_index(forward, discount, day_counter)
    let payment = @time.Date::new(2025, 6, 5)
    let coupon = @coupons_swaps.CmsCouponBase::new(
      payment,
      1.0,
      @time.Date::new(2024, 12, 5),
      payment,
      2,
      index,
      gearing=1.5,
      spread=0.001,
      day_counter~,
    )
    let fixing_date = @coupons_swaps.FloatingRateCoupon::fixingDate(coupon)
    defer @curvebase.Index::clear_fixings(index)
    @curvebase.Index::add_fixing(index, fixing_date, 0.028)
    let vol = linear_tsr_test_volatility(
      today,
      index,
      day_counter,
      @volatility.Normal,
      0.01,
    )
    let mean_reversion = @quotes.SimpleQuote::new(None)
    let pricer = @cms_pricers.LinearTsrPricer::new(
      vol,
      @quotes.quote_handle(mean_reversion),
      coupon_discount_curve=coupon_discount,
    )
    @coupons_swaps.FloatingRateCoupon::setPricer(coupon, pricer)
    let expected_rate = 1.5 * 0.028 + 0.001
    assert_true((@core.Coupon::rate(coupon) - expected_rate).abs() < 1.0e-14)
    let factor = @core.Coupon::accrual_period(coupon) *
      @yield.YieldTermStructure::discount(coupon_discount.get(), payment)
    assert_true(
      (@coupons_swaps.FloatingRateCouponPricer::swapletPrice(pricer) -
      expected_rate * factor).abs() <
      1.0e-14,
    )
    assert_true(
      (@coupons_swaps.FloatingRateCouponPricer::capletPrice(pricer, 0.02) -
      0.012 * factor).abs() <
      1.0e-14,
    )
    assert_true(
      (@coupons_swaps.FloatingRateCouponPricer::floorletPrice(pricer, 0.03) -
      0.003 * factor).abs() <
      1.0e-14,
    )
    assert_eq(
      @coupons_swaps.FloatingRateCouponPricer::capletRate(pricer, 0.03),
      0.0,
    )
    assert_eq(
      @coupons_swaps.FloatingRateCouponPricer::floorletRate(pricer, 0.02),
      0.0,
    )

    let replacement = @quotes.SimpleQuote::new(Some(0.01))
    let node = @observe.Observable::node(pricer)
    let revision = node.verify()
    @coupons_swaps.MeanRevertingPricer::setMeanReversion(
      pricer,
      @quotes.quote_handle(replacement),
    )
    assert_true(node.verify() > revision)
    let revision = node.verify()
    replacement.set_value(0.02)
    assert_true(node.verify() > revision)
    assert_eq(@coupons_swaps.MeanRevertingPricer::meanReversion(pricer), 0.02)
  })
}

///|
test "LinearTsrPricer normal cap-floor parity and coupon discount cancellation" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let forward = linear_tsr_test_curve(today, -0.003, day_counter)
    let discount = linear_tsr_test_curve(today, 0.02, day_counter)
    let index = linear_tsr_test_index(forward, discount, day_counter)
    let payment = @time.Date::new(2026, 7, 6)
    let coupon = @coupons_swaps.CmsCouponBase::new(
      payment,
      1.0,
      @time.Date::new(2026, 1, 6),
      payment,
      2,
      index,
      gearing=1.25,
      spread=0.001,
      day_counter~,
    )
    let volatility = linear_tsr_test_volatility(
      today,
      index,
      day_counter,
      @volatility.Normal,
      0.01,
    )
    let mean_reversion = @quotes.make_quote_handle(0.02)
    let market_coupon_curve = linear_tsr_test_curve(today, 0.05, day_counter)
    let settings = @cms_pricers.Settings::new()
    let default_pricer = @cms_pricers.LinearTsrPricer::new(
      volatility,
      mean_reversion,
      settings~,
    )
    ignore(settings.withRateBound())
    let discounted_pricer = @cms_pricers.LinearTsrPricer::new(
      volatility,
      mean_reversion,
      coupon_discount_curve=market_coupon_curve,
    )
    let explicit_pricer = @cms_pricers.LinearTsrPricer::new(
      volatility,
      mean_reversion,
      settings~,
    )
    for pricer in [default_pricer, discounted_pricer, explicit_pricer] {
      @coupons_swaps.FloatingRateCouponPricer::initialize(pricer, coupon)
    }
    let rate = @coupons_swaps.FloatingRateCouponPricer::swapletRate(
      default_pricer,
    )
    let discounted_rate = @coupons_swaps.FloatingRateCouponPricer::swapletRate(
      discounted_pricer,
    )
    assert_true(
      (rate - discounted_rate).abs() < 1.0e-14,
      msg="Undiscounted rate \{rate} differs from discounted rate \{discounted_rate}",
    )
    let price = @coupons_swaps.FloatingRateCouponPricer::swapletPrice(
      default_pricer,
    )
    let discounted_price = @coupons_swaps.FloatingRateCouponPricer::swapletPrice(
      discounted_pricer,
    )
    let payment_discount = @yield.YieldTermStructure::discount(
      market_coupon_curve.get(),
      payment,
    )
    assert_true((discounted_price - price * payment_discount).abs() < 1.0e-14)
    for strike in [-0.01, 0.0, 0.01] {
      let cap = @coupons_swaps.FloatingRateCouponPricer::capletRate(
        default_pricer, strike,
      )
      let floor = @coupons_swaps.FloatingRateCouponPricer::floorletRate(
        default_pricer, strike,
      )
      assert_true(
        (cap - floor - (rate - 0.001 - 1.25 * strike)).abs() < 1.0e-10,
      )
    }
    assert_true(
      @coupons_swaps.FloatingRateCouponPricer::floorletRate(
        default_pricer, -0.01,
      ) >
      0.0,
    )
    assert_eq(
      @coupons_swaps.FloatingRateCouponPricer::floorletRate(
        explicit_pricer, -0.01,
      ),
      0.0,
    )
  })
}

///|
test "LinearTsrPricer prices overnight CMS with each shifted-lognormal cutoff" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let forward = linear_tsr_test_curve(today, 0.03, day_counter)
    let ibor = @ibor.Euribor6M::new(forwarding=forward).as_ibor_index()
    let overnight = @indexes.OvernightIndex::new(
      "Linear TSR overnight",
      0,
      @currencies.eur_currency(),
      @curvebase.Index::fixing_calendar(ibor),
      day_counter,
      forwarding=forward,
    )
    let index = @coupons_swaps.OvernightIndexedSwapIndex::new(
      "Linear TSR OIS",
      @time.Period::new(2, @time.Years),
      2,
      @currencies.eur_currency(),
      overnight,
    )
    let payment = @time.Date::new(2026, 7, 6)
    let coupon = @coupons_swaps.CmsCouponBase::new(
      payment,
      1.0,
      @time.Date::new(2026, 1, 6),
      payment,
      2,
      index,
      day_counter~,
    )
    let zero_vol = linear_tsr_test_volatility(
      today,
      index,
      day_counter,
      @volatility.ShiftedLognormal,
      0.0,
      shift=0.02,
    )
    let mean_reversion = @quotes.make_quote_handle(0.0)
    let zero_pricer = @cms_pricers.LinearTsrPricer::new(
      zero_vol, mean_reversion,
    )
    @coupons_swaps.FloatingRateCouponPricer::initialize(zero_pricer, coupon)
    let fixing = @coupons_swaps.FloatingRateCoupon::fixingDate(coupon)
    let swap = index.underlying_overnight_swap(fixing)
    let fair_rate = @swapbase.FixedVsFloatingSwap::fair_rate(swap)
    let rate = @coupons_swaps.FloatingRateCouponPricer::swapletRate(zero_pricer)
    assert_true(
      (rate - fair_rate).abs() < 1.0e-14,
      msg="Zero-volatility rate \{rate} differs from OIS fair rate \{fair_rate}",
    )
    let volatility = linear_tsr_test_volatility(
      today,
      index,
      day_counter,
      @volatility.ShiftedLognormal,
      0.20,
      shift=0.02,
    )
    for
      settings in [
        @cms_pricers.Settings::new().withRateBound(),
        @cms_pricers.Settings::new().withVegaRatioAndBounds(0.01, 0.0001, 2.0),
        @cms_pricers.Settings::new().withPriceThreshold(),
        @cms_pricers.Settings::new().withBSStdDevs(),
      ] {
      let pricer = @cms_pricers.LinearTsrPricer::new(
        volatility,
        mean_reversion,
        settings~,
      )
      @coupons_swaps.FloatingRateCouponPricer::initialize(pricer, coupon)
      assert_true(
        @coupons_swaps.FloatingRateCouponPricer::capletRate(pricer, fair_rate) >
        0.0,
      )
      assert_true(
        @coupons_swaps.FloatingRateCouponPricer::floorletRate(pricer, fair_rate) >
        0.0,
      )
      assert_eq(
        @coupons_swaps.FloatingRateCouponPricer::floorletPrice(pricer, -0.02),
        0.0,
      )
    }
  })
}
