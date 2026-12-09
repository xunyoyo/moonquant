///|
fn make_historical_yoy_coupon(
  nominal : Double,
  gearing~ : Double = 1.0,
  spread~ : Double = 0.0,
  index_name~ : String = "historical-yoy-test",
  fixing~ : Double = 0.02,
) -> YoYInflationCouponBase raise @base.QlError {
  let index = @inflation_index.YoYInflationIndex::new(
    index_name,
    @indexes.EURegion,
    false,
    @time.Monthly,
    @time.Period::new(1, @time.Months),
    @currencies.eur_currency(),
  )
  @curvebase.Index::add_fixing(index, @time.Date::new(2025, 12, 1), fixing)
  YoYInflationCouponBase::new(
    @time.Date::new(2026, 1, 1),
    nominal,
    @time.Date::new(2025, 1, 1),
    @time.Date::new(2026, 1, 1),
    0,
    index,
    @time.Period::new(1, @time.Months),
    @inflation_index.AsIndex,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    gearing~,
    spread~,
  )
}

///|
test "ordinary YoY coupon initializes its pricer with the YoY dynamic type" {
  @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 1, 1)))
  let coupon = make_historical_yoy_coupon(1000000.0)
  let pricer : &InflationCouponPricer = BlackYoYInflationCouponPricer::new()
  InflationCoupon::setPricer(coupon, pricer)
  assert_true((@core.CashFlow::amount(coupon) - 20000.0).abs() < 1.0e-8)
  let coupon_view : &InflationCoupon = coupon
  assert_true(@math.close(InflationCoupon::indexFixing(coupon_view), 0.02))
}

///|
test "short YoY leg vectors repeat their final terms" {
  @observe.Settings::set(evaluation_date=Some(@time.Date::new(2027, 1, 1)))
  let index = @inflation_index.YoYInflationIndex::new(
    "short-leg-yoy-test",
    @indexes.EURegion,
    false,
    @time.Monthly,
    @time.Period::new(1, @time.Months),
    @currencies.eur_currency(),
  )
  @curvebase.Index::add_fixing(index, @time.Date::new(2025, 12, 1), 0.04)
  @curvebase.Index::add_fixing(index, @time.Date::new(2026, 12, 1), 0.04)
  let calendar_impl : &@time.CalendarImpl? = Some(@time.NullCalendar::new())
  let calendar = @time.Calendar::new(implementation=calendar_impl)
  let schedule = @schedules.Schedule::from_dates(
    [
      @time.Date::new(2025, 1, 1),
      @time.Date::new(2026, 1, 1),
      @time.Date::new(2027, 1, 1),
    ],
    calendar~,
  )
  let leg = yoyInflationLeg(
      schedule,
      calendar,
      index,
      @time.Period::new(1, @time.Months),
      @inflation_index.AsIndex,
    )
    .withPaymentDayCounter(@daycounters.Actual365Fixed::new().to_day_counter())
    .withNotionals(1000000.0)
    .withFixingDays(0)
    .withGearings(2.0)
    .withSpreads(0.01)
    .withCaps(0.03)
    .build()
  assert_eq(leg.length(), 2)
  for flow in leg {
    let inflation_coupon = match as_inflation_coupon(flow) {
      Some(value) => value
      None => @base.ql_fail("YoY leg item is not an inflation coupon")
    }
    assert_true(InflationCoupon::pricer(inflation_coupon) is None)
    let coupon = match @core.CashFlow::as_coupon(flow) {
      Some(value) => value
      None => @base.ql_fail("YoY leg item is not a coupon")
    }
    assert_eq(@core.Coupon::nominal(coupon), 1000000.0)
    match InflationCoupon::as_yoy_coupon(inflation_coupon) {
      Some(_) => ()
      None => @base.ql_fail("YoY leg item is not a YoY coupon")
    }
  }
  let volatility = @volatility.ConstantYoYOptionletVolatility::new(
    0.0,
    0,
    calendar,
    @time.Unadjusted,
    @daycounters.Actual365Fixed::new().to_day_counter(),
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
  let pricer : &InflationCouponPricer = BlackYoYInflationCouponPricer::new(
    volatility=volatility_handle,
  )
  setCouponPricer(leg, pricer)
  for flow in leg {
    assert_true((@core.CashFlow::amount(flow) - 30000.0).abs() < 1.0e-8)
  }

  let sparse_caps_leg = yoyInflationLeg(
      schedule,
      calendar,
      index,
      @time.Period::new(1, @time.Months),
      @inflation_index.AsIndex,
    )
    .withPaymentDayCounter(@daycounters.Actual365Fixed::new().to_day_counter())
    .withNotionals(1000000.0)
    .withCapsArray([@base.null(), 0.03])
    .build()
  for flow in sparse_caps_leg {
    let coupon = match as_inflation_coupon(flow) {
      Some(value) => value
      None => @base.ql_fail("sparse caps leg item is not an inflation coupon")
    }
    assert_true(InflationCoupon::pricer(coupon) is None)
  }

  let uncapped_leg = yoyInflationLeg(
      schedule,
      calendar,
      index,
      @time.Period::new(1, @time.Months),
      @inflation_index.AsIndex,
    )
    .withPaymentDayCounter(@daycounters.Actual365Fixed::new().to_day_counter())
    .withNotionals(1000000.0)
    .build()
  let mut shared_pricer_node : @observe.Node? = None
  for flow in uncapped_leg {
    let coupon = match as_inflation_coupon(flow) {
      Some(value) => value
      None => @base.ql_fail("uncapped leg item is not an inflation coupon")
    }
    let pricer = match InflationCoupon::pricer(coupon) {
      Some(value) => value
      None => @base.ql_fail("uncapped leg pricer was not installed")
    }
    let pricer_node = @observe.Observable::node(pricer)
    match shared_pricer_node {
      Some(first_node) => assert_true(physical_equal(first_node, pricer_node))
      None => shared_pricer_node = Some(pricer_node)
    }
  }
}
