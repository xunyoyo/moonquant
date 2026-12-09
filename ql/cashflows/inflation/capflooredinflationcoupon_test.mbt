///|
fn make_cap_floor_coupon(
  gearing : Double,
  cap : Double,
  floor : Double,
  spread~ : Double = 0.0,
) -> CappedFlooredYoYInflationCoupon raise @base.QlError {
  let index = @inflation_index.YoYInflationIndex::new(
    "test-yoy-inflation",
    @indexes.EURegion,
    false,
    @time.Monthly,
    @time.Period::new(1, @time.Months),
    @currencies.eur_currency(),
  )
  CappedFlooredYoYInflationCoupon::new(
    @time.Date::new(2026, 1, 2),
    100.0,
    @time.Date::new(2025, 1, 2),
    @time.Date::new(2026, 1, 2),
    0,
    index,
    @time.Period::new(1, @time.Months),
    @inflation_index.AsIndex,
    @time.DayCounter::new(),
    gearing~,
    spread~,
    cap~,
    floor~,
  )
}

///|
test "cap and floor strikes account for gearing and spread" {
  let coupon = make_cap_floor_coupon(2.0, 0.04, 0.01, spread=0.01)
  assert_true(coupon.isCapped())
  assert_true(coupon.isFloored())
  assert_eq(coupon.cap(), 0.04)
  assert_eq(coupon.floor(), 0.01)
  assert_true(@math.close(coupon.effectiveCap(), 0.015))
  assert_true(@math.close(coupon.effectiveFloor(), 0.0))
}

///|
test "negative gearing reverses cap and floor roles" {
  let coupon = make_cap_floor_coupon(-2.0, 0.04, 0.01)
  assert_true(coupon.isCapped())
  assert_true(coupon.isFloored())
  assert_eq(coupon.cap(), 0.04)
  assert_eq(coupon.floor(), 0.01)
  assert_true(@math.close(coupon.effectiveCap(), -0.005))
  assert_true(@math.close(coupon.effectiveFloor(), -0.02))
}

///|
test "cap below floor is rejected" {
  let result : Result[CappedFlooredYoYInflationCoupon, @base.QlError] = Ok(
    make_cap_floor_coupon(1.0, 0.01, 0.02),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Requirement(_)))
}

///|
test "caplet calculation initializes the current capped coupon first" {
  @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 1, 1)))
  let index = @inflation_index.YoYInflationIndex::new(
    "capped-yoy-order-test",
    @indexes.EURegion,
    false,
    @time.Monthly,
    @time.Period::new(1, @time.Months),
    @currencies.eur_currency(),
  )
  @curvebase.Index::add_fixing(index, @time.Date::new(2025, 12, 1), 0.04)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let calendar_impl : &@time.CalendarImpl? = Some(@time.NullCalendar::new())
  let calendar = @time.Calendar::new(implementation=calendar_impl)
  let volatility = @volatility.ConstantYoYOptionletVolatility::new(
    0.0,
    0,
    calendar,
    @time.Unadjusted,
    day_counter,
    @time.Period::new(1, @time.Months),
    @time.Monthly,
    false,
  )
  let volatility_handle : @observe.Handle[
    &@volatility.YoYOptionletVolatilitySurface,
  ] = @observe.Handle::new(fn(
    surface : &@volatility.YoYOptionletVolatilitySurface,
  ) {
    @observe.Observable::node(surface)
  })
  volatility_handle.link_to(Some(volatility))
  let pricer = BlackYoYInflationCouponPricer::new(volatility=volatility_handle)
  let coupon = CappedFlooredYoYInflationCoupon::new(
    @time.Date::new(2026, 1, 1),
    100.0,
    @time.Date::new(2025, 1, 1),
    @time.Date::new(2026, 1, 1),
    0,
    index,
    @time.Period::new(1, @time.Months),
    @inflation_index.Flat,
    day_counter,
    cap=0.03,
  )
  coupon.setPricer(pricer)
  let result : Result[Double, @base.QlError] = Ok(coupon.rate()) catch {
    error => Err(error)
  }
  match result {
    Ok(rate) => assert_true((rate - 0.03).abs() < 1.0e-12)
    Err(error) => assert_eq(error.message(), "")
  }
  for
    view in [
      InflationCoupon::as_yoy_coupon(coupon),
      YoYInflationCoupon::as_yoy_coupon(coupon),
    ] {
    guard view is Some(yoy) else { fail("missing capped YoY coupon") }
    assert_true(@math.close(InflationCoupon::rate(yoy), 0.03))
    assert_true(@math.close(@core.Coupon::rate(yoy), 0.03))
    assert_true(@math.close(@core.CashFlow::amount(yoy), 3.0))
  }
}

///|
test "direct YoY pricer assignment updates the explicitly held underlying" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 1, 1)))
    let underlying = make_historical_yoy_coupon(
      100.0,
      index_name="wrapped-yoy-pricer",
      fixing=0.04,
    )
    let wrapped = CappedFlooredYoYInflationCoupon::with_underlying(
      underlying,
      0.03,
      @base.null(),
    )
    let vol = test_yoy_volatility_handle(0.20)
    let first = BlackYoYInflationCouponPricer::new(volatility=vol)
    let second = BlackYoYInflationCouponPricer::new(volatility=vol)
    let outer = CappedFlooredYoYInflationCoupon::with_underlying(
      wrapped,
      @base.null(),
      @base.null(),
    )
    // The leg calls the setter on InflationCoupon.
    setCouponPricer([wrapped], second)
    assert_true(InflationCoupon::pricer(underlying) is None)
    assert_true(InflationCoupon::pricer(outer) is None)
    for pricer in [first, second] {
      wrapped.setPricer(pricer)
      for coupon in ([wrapped, underlying] : Array[&InflationCoupon]) {
        guard coupon.pricer() is Some(installed) else { fail("missing pricer") }
        assert_true(
          physical_equal(
            @observe.Observable::node(installed),
            @observe.Observable::node(pricer),
          ),
        )
      }
      assert_true(@math.close(wrapped.underlyingRate(), 0.04))
      assert_true(@math.close(wrapped.rate(), 0.03))
    }
    outer.setPricer(first)
    for coupon in ([outer, wrapped] : Array[&InflationCoupon]) {
      guard coupon.pricer() is Some(installed) else {
        fail("missing outer pricer")
      }
      assert_true(
        physical_equal(
          @observe.Observable::node(installed),
          @observe.Observable::node(first),
        ),
      )
    }
    guard InflationCoupon::pricer(underlying) is Some(retained) else {
      fail("missing underlying pricer")
    }
    assert_true(
      physical_equal(
        @observe.Observable::node(retained),
        @observe.Observable::node(second),
      ),
    )
    assert_true(@math.close(outer.rate(), 0.03))
    guard InflationCoupon::as_yoy_coupon(outer) is Some(yoy) else {
      fail("missing outer coupon")
    }
    assert_true(@math.close(InflationCoupon::rate(yoy), 0.03))
    let index = YoYInflationCoupon::yoyIndex(underlying)
    @curvebase.Index::add_fixing(
      index,
      @time.Date::new(2025, 12, 1),
      0.02,
      force_overwrite=true,
    )
    for coupon in ([underlying, wrapped, yoy] : Array[&InflationCoupon]) {
      assert_true(@math.close(InflationCoupon::rate(coupon), 0.02))
    }
    @curvebase.Index::clear_fixings(index)
  })
}

///|
test "wrapping a YoY coupon creates independent pricer state" {
  let index = @inflation_index.YoYInflationIndex::new(
    "wrapped-yoy-state-test",
    @indexes.EURegion,
    false,
    @time.Monthly,
    @time.Period::new(1, @time.Months),
    @currencies.eur_currency(),
  )
  @curvebase.Index::add_fixing(index, @time.Date::new(2025, 12, 1), 0.02)
  let underlying = YoYInflationCouponBase::new(
    @time.Date::new(2026, 1, 1),
    100.0,
    @time.Date::new(2025, 1, 1),
    @time.Date::new(2026, 1, 1),
    0,
    index,
    @time.Period::new(1, @time.Months),
    @inflation_index.Flat,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let pricer : &InflationCouponPricer = BlackYoYInflationCouponPricer::new()
  InflationCoupon::setPricer(underlying, pricer)
  let wrapped = CappedFlooredYoYInflationCoupon::with_underlying(
    underlying,
    0.03,
    @base.null(),
  )
  assert_true(InflationCoupon::pricer(wrapped) is None)
  assert_true(InflationCoupon::pricer(underlying) is Some(_))
  assert_true(
    !physical_equal(
      @observe.Observable::node(wrapped),
      @observe.Observable::node(underlying),
    ),
  )
}

///|
test "capped coupon update preserves its calculated state" {
  let coupon = make_cap_floor_coupon(1.0, 0.03, @base.null())
  @observe.LazyObjectBehavior::set_calculated(coupon, true)
  @observe.LazyObjectBehavior::update(coupon)
  assert_true(@observe.LazyObjectBehavior::is_calculated(coupon))
}
