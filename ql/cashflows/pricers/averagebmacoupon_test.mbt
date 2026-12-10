// Regression tests for AverageBMACoupon dispatch through its base traits.

///|
test "average BMA calculates and recalculates through cash-flow views" {
  @observe.with_saved_settings(() => {
    let fixing = @time.Date::new(2026, 1, 7)
    let start = @time.Date::new(2026, 1, 8)
    let end = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(end))
    let index = @indexes.BMAIndex::new()
    @curvebase.Index::clear_fixings(index)
    defer @curvebase.Index::clear_fixings(index)
    @curvebase.Index::add_fixing(index, fixing, 0.03)
    let coupon = @pricers.AverageBMACoupon::new(end, 100.0, start, end, index)
    let leg = @pricers.AverageBMALeg::new(
        @schedules.Schedule::from_dates(
          [start, end],
          calendar=@time.Calendar::new(
            implementation=Some(@time.NullCalendar::new()),
          ),
        ),
        index,
      )
      .withNotionals(100.0)
      .build()
    let cashflow = leg[0]
    guard @pricers.as_average_bma_coupon(cashflow) is Some(recovered) else {
      fail("expected an average BMA coupon")
    }
    @observe.LazyObjectBehavior::calculate(coupon)
    @testkit.assert_golden(
      @core.Coupon::rate(coupon),
      0.03,
      atol=1.0e-14,
      rtol=0.0,
    )
    @core.CashFlow::perform_calculations(cashflow)
    @observe.LazyObjectBehavior::recalculate(cashflow)
    @testkit.assert_golden(
      @core.Coupon::rate(recovered),
      0.03,
      atol=1.0e-14,
      rtol=0.0,
    )
    @curvebase.Index::add_fixing(index, fixing, 0.04, force_overwrite=true)
    @observe.LazyObjectBehavior::recalculate(coupon)
    @testkit.assert_golden(
      @core.Coupon::rate(coupon),
      0.04,
      atol=1.0e-14,
      rtol=0.0,
    )
    let floating : &@coupons_swaps.FloatingRateCoupon = recovered
    @core.CashFlow::perform_calculations(cashflow)
    @testkit.assert_golden(
      floating.floating_rate_base().rate,
      0.04,
      atol=1.0e-14,
      rtol=0.0,
    )
    @observe.LazyObjectBehavior::recalculate(floating)
    @testkit.assert_golden(
      @core.Coupon::rate(floating),
      0.04,
      atol=1.0e-14,
      rtol=0.0,
    )
  })
}

///|
test "average BMA leg preserves coupon identity and supports all pricer setters" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 5)
    let start = @time.Date::new(2026, 1, 8)
    let end = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.03, dc,
    )
    let handle = @observe.Handle::new(term_structure => {
      @observe.Observable::node(term_structure)
    })
    handle.link_to(Some(curve))
    let index = @indexes.BMAIndex::new(forwarding=handle)
    let schedule = @schedules.Schedule::from_dates(
      [start, end],
      calendar=@time.Calendar::new(
        implementation=Some(@time.NullCalendar::new()),
      ),
    )
    let leg = @pricers.AverageBMALeg::new(schedule, index)
      .withNotionals(100.0)
      .build()
    let cashflow = leg[0]
    guard @pricers.as_average_bma_coupon(cashflow) is Some(coupon) &&
      @coupons_swaps.as_floating_rate_coupon(cashflow) is Some(floating) &&
      floating.pricer() is Some(original) else {
      fail("expected the original coupon and default pricer")
    }
    assert_true(
      physical_equal(
        @observe.Observable::node(coupon),
        @observe.Observable::node(floating),
      ),
    )
    assert_true(
      physical_equal(
        @observe.Observable::node(coupon),
        @observe.Observable::node(cashflow),
      ),
    )
    assert_eq(coupon.fixingDates(), [
      start.sub_days(1),
      end.sub_days(1),
      end.add_days(6),
    ])
    let expected = @curvebase.Index::fixing(index, start.sub_days(1))
    let fixings = coupon.indexFixings()
    assert_eq(fixings.length(), 3)
    assert_eq(fixings[0], expected)
    @observe.LazyObjectBehavior::recalculate(floating)
    @testkit.assert_golden(
      @core.Coupon::rate(floating),
      expected,
      atol=1.0e-14,
      rtol=0.0,
    )

    let other = @pricers.AverageBMACoupon::new(
      end,
      100.0,
      start,
      end,
      index,
      gearing=2.0,
    )
    guard @coupons_swaps.FloatingRateCoupon::pricer(other) is Some(replacement) else {
      fail("expected a replacement pricer")
    }
    @coupons_swaps.setCouponPricer(leg, replacement)
    assert_bma_pricer(coupon, replacement)
    @coupons_swaps.setCouponPricers(leg, [original])
    assert_bma_pricer(coupon, original)
    @coupons_swaps.setCouponPricersFirstMatching(leg, replacement, original)
    assert_bma_pricer(coupon, replacement)
    @testkit.assert_golden(
      @core.Coupon::rate(floating),
      expected,
      atol=1.0e-14,
      rtol=0.0,
    )

    let fixed : &@core.CashFlow = @core.SimpleCashFlow::new(100.0, end)
    assert_true(@pricers.as_average_bma_coupon(fixed) is None)
    assert_true(@coupons_swaps.as_floating_rate_coupon(fixed) is None)
  })
}

///|
fn assert_bma_pricer(
  coupon : @pricers.AverageBMACoupon,
  expected : &@coupons_swaps.FloatingRateCouponPricer,
) -> Unit raise {
  guard @coupons_swaps.FloatingRateCoupon::pricer(coupon) is Some(actual) else {
    fail("expected a coupon pricer")
  }
  assert_true(
    physical_equal(
      @observe.Observable::node(actual),
      @observe.Observable::node(expected),
    ),
  )
}
