// Ported from QuantLib v1.44 test-suite/overnightindexedcoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 StatPro Italia srl

///|
fn add_black_overnight_leg_fixings(
  index : @indexes.OvernightIndex,
) -> Unit raise @base.QlError {
  let fixings = [
    (2025, 6, 2, 0.0435),
    (2025, 6, 3, 0.0432),
    (2025, 6, 4, 0.0428),
    (2025, 6, 5, 0.0429),
    (2025, 6, 6, 0.0429),
    (2025, 6, 9, 0.0429),
    (2025, 6, 10, 0.0428),
    (2025, 6, 11, 0.0428),
    (2025, 6, 12, 0.0428),
    (2025, 6, 13, 0.0428),
    (2025, 6, 16, 0.0432),
    (2025, 6, 17, 0.0431),
    (2025, 6, 18, 0.0428),
    (2025, 6, 20, 0.0429),
    (2025, 6, 23, 0.0429),
    (2025, 6, 24, 0.0430),
    (2025, 6, 25, 0.0436),
    (2025, 6, 26, 0.0440),
    (2025, 6, 27, 0.0439),
    (2025, 6, 30, 0.0445),
    (2025, 7, 1, 0.0444),
    (2025, 7, 2, 0.0440),
    (2025, 7, 3, 0.0435),
    (2025, 7, 7, 0.0433),
    (2025, 7, 8, 0.0434),
    (2025, 7, 9, 0.0432),
    (2025, 7, 10, 0.0431),
    (2025, 7, 11, 0.0431),
    (2025, 7, 14, 0.0433),
    (2025, 7, 15, 0.0437),
    (2025, 7, 16, 0.0434),
    (2025, 7, 17, 0.0434),
    (2025, 7, 18, 0.0430),
    (2025, 7, 21, 0.0428),
    (2025, 7, 22, 0.0428),
    (2025, 7, 23, 0.0428),
    (2025, 7, 24, 0.0430),
    (2025, 7, 25, 0.0436),
    (2025, 7, 28, 0.0436),
    (2025, 7, 29, 0.0436),
    (2025, 7, 30, 0.0432),
    (2025, 7, 31, 0.0439),
    (2025, 8, 1, 0.0434),
  ]
  let dates = []
  let rates = []
  for fixing in fixings {
    let (year, month, day, rate) = fixing
    dates.push(@time.Date::new(year, month, day))
    rates.push(rate)
  }
  @curvebase.Index::add_fixings_from_arrays(index, dates, rates)
}

///|
fn black_overnight_leg_forecast(
  today : @time.Date,
  day_counter : @time.DayCounter,
) -> &@yield.YieldTermStructure raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.UnitedStates::new(market=@calendars.SOFR)),
  )
  let cubic = @interpolations.Cubic::new()
  let interpolator = @interpolations.InterpolationFactory::with_update_flag((
    times,
    rates,
    update,
  ) => cubic.interpolate(times, rates, update~))
  let curve : &@yield.YieldTermStructure = @yield.ZeroCurve::new(
    [
      today,
      @time.Date::new(2025, 7, 30),
      @time.Date::new(2025, 8, 29),
      @time.Date::new(2025, 9, 30),
      @time.Date::new(2025, 12, 30),
      @time.Date::new(2026, 3, 30),
      @time.Date::new(2026, 6, 30),
    ],
    [0.0434, 0.0436, 0.0431, 0.0413, 0.0390, 0.0370, 0.0348],
    day_counter,
    calendar~,
    interpolator~,
  )
  @curvebase.TermStructure::enable_extrapolation(curve)
  curve
}

///|
test "overnightindexedcoupon.cpp::testOvernightLegWithCapsAndFloors" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 6, 1)
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let forecast = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    let sofr = @ibor.Sofr::new(forwarding=forecast).as_overnight_index()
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
    @curvebase.Index::clear_fixings(sofr)
    add_black_overnight_leg_fixings(sofr)
    forecast.link_to(Some(black_overnight_leg_forecast(today, day_counter)))

    let calendar = @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(market=@calendars.GovernmentBond),
      ),
    )
    let schedule = @schedules.Schedule::new(
      @time.Date::new(2025, 7, 1),
      @time.Date::new(2026, 7, 1),
      @time.Period::new(3, @time.Months),
      calendar,
      @time.ModifiedFollowing,
      @time.ModifiedFollowing,
      @time.Forward,
      false,
    )
    let discount = @yield.FlatForward::with_settlement_days_rate(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      0.0015,
      day_counter,
    )
    let caps = [0.0435, 0.0435, 0.04, 0.04]
    let floors = [0.025, 0.025, 0.025, 0.025]
    let vol = @observe.Handle::new(surface => @observe.Observable::node(surface))
    vol.link_to(Some(black_overnight_test_vol(today, day_counter, 0.05)))
    let pricer = @pricers.BlackCompoundingOvernightIndexedCouponPricer::new(
      volatility=vol,
    )
    let leg = @coupons_swaps.OvernightLeg::new(schedule, sofr)
      .withNotional(1000000.0)
      .withPaymentDayCounter(day_counter)
      .withAveragingMethod(@core.Compound)
      .withLockoutDays(0)
      .withObservationShift(value=false)
      .withTelescopicValueDates(value=false)
      .withCaps(caps)
      .withFloors(floors)
      .withCouponPricer(pricer)
      .build()
    assert_eq(leg.length(), 4)

    let mut npv = 0.0
    for i, cashflow in leg {
      let coupon = match
        @coupons_swaps.as_capped_floored_overnight_indexed_coupon(cashflow) {
        Some(coupon) => coupon
        None =>
          fail("Expected a CappedFlooredOvernightIndexedCoupon in the leg")
      }
      @testkit.assert_close_percent(coupon.cap(), caps[i], 1.0e-12)
      @testkit.assert_close_percent(coupon.floor(), floors[i], 1.0e-12)
      assert_true(coupon.isCapped())
      assert_true(coupon.isFloored())
      npv += @core.CashFlow::amount(coupon) *
        discount.discount(@observe.Event::date(coupon))
    }
    @testkit.assert_golden(npv, 34648.328606210489, atol=1.0e-8, rtol=0.0)
  })
}
