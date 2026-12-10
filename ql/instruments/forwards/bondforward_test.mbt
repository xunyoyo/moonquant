// Ported from QuantLib v1.44 test-suite/bondforward.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2022 Marcin Rybacki

///|
fn bondforward_test_build_forward() -> (
  @forwards.BondForward,
  &@bonds.Bond,
  @time.Date,
) raise @base.QlError {
  let today = @time.Date::new(2022, 3, 7)
  @observe.Settings::set(evaluation_date=Some(today))

  let calendar_impl : &@time.CalendarImpl = @calendars.TARGET::new()
  let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
  let issue = @time.Date::new(2015, 8, 15)
  let maturity = @time.Date::new(2046, 8, 15)
  let schedule = @schedules.Schedule::new(
    issue,
    maturity,
    @time.Period::new(1, @time.Years),
    calendar,
    @time.Following,
    @time.Following,
    @time.Backward,
    false,
  )
  let bond_day_counter = @daycounters.ActualActual::new(
    @daycounters.ActualActualConvention::ISDA,
  ).to_day_counter()
  let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
    2,
    1.0e5,
    schedule,
    [0.025],
    bond_day_counter,
  )

  let curve_day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.0004977, curve_day_counter,
  )
  let curve_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(fn(
      curve,
    ) {
      @observe.Observable::node(curve)
    },
  )
  curve_handle.link_to(Some(curve))

  let engine = @bonds.DiscountingBondEngine::new(discount_curve=curve_handle)
  @bonds.set_bond_pricing_engine(bond, engine)

  let delivery = @time.Date::new(2022, 3, 10)
  let forward_day_counter = @daycounters.ActualActual::new(
    @daycounters.ActualActualConvention::ISDA,
  ).to_day_counter()
  let bond_forward = @forwards.BondForward::new(
    today,
    delivery,
    @valuation.Long,
    0.0,
    2,
    forward_day_counter,
    calendar,
    @time.Following,
    bond,
    discount_curve=curve_handle,
    income_discount_curve=curve_handle,
  )
  (bond_forward, bond, delivery)
}

///|
test "bondforward.cpp::testFuturesPriceReplication" {
  @testkit.with_saved_settings(() => {
    let (bond_forward, _, _) = bondforward_test_build_forward()
    let conversion_factor = 0.76871
    let futures_price = bond_forward.clean_forward_price() / conversion_factor
    @testkit.assert_golden(futures_price, 207.47, atol=1.0e-2, rtol=0.0)
  })
}

///|
test "bondforward.cpp::testCleanForwardPriceReplication" {
  @testkit.with_saved_settings(() => {
    let (bond_forward, bond, delivery) = bondforward_test_build_forward()
    let clean_forward_price = bond_forward.clean_forward_price()
    let expected_clean_forward_price = @forwards.Forward::forward_value(
        bond_forward,
      ) -
      @bonds.Bond::accrued_amount(bond, date=delivery)
    @testkit.assert_golden(
      clean_forward_price,
      expected_clean_forward_price,
      atol=1.0e-2,
      rtol=0.0,
    )
  })
}

///|
test "bondforward.cpp::testThatForwardValueIsEqualToSpotValueIfNoIncome" {
  @testkit.with_saved_settings(() => {
    let (bond_forward, bond, _) = bondforward_test_build_forward()
    let forward_value = @forwards.Forward::forward_value(bond_forward)
    let underlying_dirty_price = bond.dirty_price()
    @testkit.assert_golden(
      forward_value,
      underlying_dirty_price,
      atol=1.0e-2,
      rtol=0.0,
    )
  })
}
