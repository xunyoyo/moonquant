// Ported from QuantLib v1.44 test-suite/overnightindexedswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Roland Lichters
// Copyright (C) 2014 Peter Caspers
// Copyright (C) 2026 Sergio Araujo
// Copyright (C) 2026 Kyrylo Protsenko

///|
test "overnightindexedswap.cpp::testNonstandardSwapConversionPreservesObservationConventions" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2025, 6, 30)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
        @observe.Observable::node(value)
      },
    )
    curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.03, dc)))
    let sofr = @ibor.Sofr::new(forwarding=curve).as_overnight_index()
    let calendar = @indexes.InterestRateIndex::fixing_calendar(sofr)
    let start = calendar.advance_period(
      today,
      @time.Period::new(1, @time.Years),
    )
    let end = calendar.advance_period(start, @time.Period::new(2, @time.Years))
    let schedule = @schedules.Schedule::new(
      start,
      end,
      @time.Period::new(6, @time.Months),
      calendar,
      @time.ModifiedFollowing,
      @time.ModifiedFollowing,
      @time.Forward,
      false,
    )
    let source = @coupons_swaps.OvernightIndexedSwap::new(
      @swap.Payer,
      1.0,
      schedule,
      0.03,
      dc,
      sofr,
      spread=0.0,
      payment_lag=2,
      payment_adjustment=@time.Following,
      payment_calendar=calendar,
      telescopic_value_dates=true,
      averaging_method=@core.Compound,
      lookback_days=5,
      lockout_days=2,
      observation_shift=true,
    )
    let converted = @swaps.NonstandardSwap::from_vanilla(source)
    guard @coupons_swaps.as_overnight_indexed_coupon(source.overnight_leg()[0])
      is Some(source_coupon) else {
      fail("expected an overnight coupon in the source swap")
    }
    guard @coupons_swaps.as_overnight_indexed_coupon(converted.floatingLeg()[0])
      is Some(converted_coupon) else {
      fail("expected an overnight coupon in the converted swap")
    }
    assert_eq(
      @coupons_swaps.FloatingRateCoupon::fixingDays(converted_coupon),
      @coupons_swaps.FloatingRateCoupon::fixingDays(source_coupon),
    )
    assert_eq(converted_coupon.lockoutDays(), source_coupon.lockoutDays())
    assert_eq(
      converted_coupon.applyObservationShift(),
      source_coupon.applyObservationShift(),
    )
    assert_eq(converted_coupon.valueDates(), source_coupon.valueDates())
    assert_eq(converted_coupon.fixingDates(), source_coupon.fixingDates())

    let simple_source = @coupons_swaps.OvernightIndexedSwap::new(
      @swap.Payer,
      1.0,
      schedule,
      0.03,
      dc,
      sofr,
      spread=0.0,
      payment_lag=2,
      payment_adjustment=@time.Following,
      payment_calendar=calendar,
      telescopic_value_dates=false,
      averaging_method=@core.Simple,
    )
    let simple_converted = @swaps.NonstandardSwap::from_vanilla(simple_source)
    guard @coupons_swaps.as_overnight_indexed_coupon(
        simple_converted.floatingLeg()[0],
      )
      is Some(simple_coupon) else {
      fail("expected an overnight coupon in the simple converted swap")
    }
    assert_true(simple_coupon.averagingMethod() == @core.Simple)

    let engine = @swap.DiscountingSwapEngine::new(discount_curve=curve)
    @swap.set_swap_pricing_engine(source, engine)
    @swap.set_swap_pricing_engine(converted, engine)
    @swap.set_swap_pricing_engine(simple_source, engine)
    @swap.set_swap_pricing_engine(simple_converted, engine)
    @testkit.assert_golden(
      @valuation.Instrument::npv(converted) - @valuation.Instrument::npv(source),
      0.0,
      atol=1.0e-12,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(simple_converted) -
      @valuation.Instrument::npv(simple_source),
      0.0,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}
