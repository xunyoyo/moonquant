// Ported from QuantLib v1.44 test-suite/cashflows.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009, 2012 StatPro Italia srl
// Copyright (C) 2026 Kyrylo Protsenko

///|
fn stub_test_curve(
  date : @time.Date,
  rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(value => @observe.Observable::node(value))
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    date,
    rate,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  handle.link_to(Some(curve))
  handle
}

///|
fn stub_test_schedule(
  dates : ArrayView[@time.Date],
  calendar : @time.Calendar,
  regular : ArrayView[Bool],
  rule~ : @time.DateGeneration = @time.Backward,
) -> @schedules.Schedule raise @base.QlError {
  @schedules.Schedule::from_dates(
    dates,
    calendar~,
    convention=@time.ModifiedFollowing,
    tenor=@time.Period::new(3, @time.Months),
    rule~,
    end_of_month=true,
    is_regular=regular,
  )
}

///|
fn stub_test_leg(
  schedule : @schedules.Schedule,
  index : @indexes.IborIndex,
  selection : StubIndexSelection,
) -> Array[&@core.CashFlow] raise @base.QlError {
  IborLeg::new(schedule, index)
  .with_notional(1.0)
  .with_indexed_coupons()
  .with_stub_index_selection(selection)
  .build()
}

///|
fn stub_test_coupon(flow : &@core.CashFlow) -> StubIborCoupon raise {
  match as_stub_ibor_coupon(flow) {
    Some(coupon) => coupon
    None => fail("expected StubIborCoupon")
  }
}

///|
fn assert_stub_interpolation(
  coupon : StubIborCoupon,
  start : @time.Date,
  end : @time.Date,
  short : @indexes.IborIndex,
  long : @indexes.IborIndex,
) -> Unit raise {
  let fixing = FloatingRateCoupon::fixingDate(coupon)
  let short_end = short.maturity_date(start)
  let long_end = long.maturity_date(start)
  let weight = end.days_since(short_end).to_double() /
    long_end.days_since(short_end).to_double()
  let short_rate = @curvebase.Index::fixing(short, fixing)
  let long_rate = @curvebase.Index::fixing(long, fixing)
  let expected = short_rate + (long_rate - short_rate) * weight
  @testkit.assert_golden(
    IborCoupon::indexFixing(coupon),
    expected,
    atol=1.0e-14,
    rtol=0.0,
  )
}

///|
test "cashflows.cpp::testInterpolatedIborStubCoupon" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 5, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let two_curve = stub_test_curve(today, 0.02)
    let three_curve = stub_test_curve(today, 0.04)
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.NewZealand::new()),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let tenor = @time.Period::new(3, @time.Months)
    let short = @indexes.IborIndex::new(
      "Bkbm",
      @time.Period::new(2, @time.Months),
      0,
      @currencies.nzd_currency(),
      calendar,
      @time.ModifiedFollowing,
      false,
      dc,
      forwarding=two_curve,
    )
    let long = @indexes.IborIndex::new(
      "Bkbm",
      tenor,
      0,
      @currencies.nzd_currency(),
      calendar,
      @time.ModifiedFollowing,
      false,
      dc,
      forwarding=three_curve,
    )
    let start = @time.Date::new(2026, 5, 29)
    let end = @time.Date::new(2027, 2, 28)
    let schedule = @schedules.MakeSchedule::new()
      .from(start)
      .to(end)
      .with_tenor(tenor)
      .with_calendar(calendar)
      .with_convention(@time.ModifiedFollowing)
      .backwards()
      .build()
    assert_false(schedule.is_regular(1))
    assert_true(schedule[1] == @time.Date::new(2026, 8, 28))
    let selection = StubIndexSelection::new(Interpolated, [
      Some(short),
      Some(long),
    ])
    let leg = stub_test_leg(schedule, long, selection)
    let coupon = stub_test_coupon(leg[0])
    assert_true(as_stub_ibor_coupon(leg[1]) is None)
    assert_true(short.maturity_date(start) == @time.Date::new(2026, 7, 29))
    assert_true(long.maturity_date(start) == @time.Date::new(2026, 8, 31))
    assert_stub_interpolation(
      coupon,
      start,
      @core.Coupon::accrual_end_date(coupon),
      short,
      long,
    )
    let closest = StubIndexSelection::new(ClosestIndex, [
      Some(short),
      Some(long),
    ])
    let closest_coupon = stub_test_coupon(
      stub_test_leg(schedule, long, closest)[0],
    )
    let long_rate = @curvebase.Index::fixing(
      long,
      FloatingRateCoupon::fixingDate(coupon),
    )
    @testkit.assert_golden(
      IborCoupon::indexFixing(closest_coupon),
      long_rate,
      atol=1.0e-14,
      rtol=0.0,
    )
    let par = Ok(
      IborLeg::new(schedule, long)
      .with_notional(1.0)
      .with_indexed_coupons(indexed=false)
      .with_stub_index_selection(selection)
      .build(),
    ) catch {
      error => Err(error)
    }
    assert_true(par is Err(@base.Requirement(_)))
    let duplicate = StubIndexSelection::new(Interpolated, [
      Some(short),
      Some(long),
      Some(long),
    ])
    let duplicate_result = Ok(stub_test_leg(schedule, long, duplicate)) catch {
      error => Err(error)
    }
    assert_true(duplicate_result is Err(@base.Requirement(_)))
    let default_selection = StubIndexSelection::default_selection()
    assert_true(default_selection.empty())
    assert_true(
      as_stub_ibor_coupon(stub_test_leg(schedule, long, default_selection)[0])
      is None,
    )
    let empty = Ok(StubIndexSelection::new(Interpolated, [])) catch {
      error => Err(error)
    }
    assert_true(empty is Err(@base.Requirement(_)))
    let null_candidate = Ok(
      StubIndexSelection::new(Interpolated, [Some(short), None]),
    ) catch {
      error => Err(error)
    }
    assert_true(null_candidate is Err(@base.Requirement(_)))
  })
}

///|
test "cashflows.cpp::testIborStubInterpolationEndpointsAndRegularSchedule" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 5, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let short = @ibor.Bkbm2M::new(forwarding=stub_test_curve(today, 0.02)).as_ibor_index()
    let long = @ibor.Bkbm3M::new(forwarding=stub_test_curve(today, 0.04)).as_ibor_index()
    let start = @time.Date::new(2026, 5, 29)
    let selection = StubIndexSelection::new(Interpolated, [
      Some(short),
      Some(long),
    ])
    for endpoint in [short, long] {
      let end = endpoint.maturity_date(start)
      let schedule = stub_test_schedule(
        [start, end],
        @curvebase.Index::fixing_calendar(endpoint),
        [false],
      )
      let coupon = stub_test_coupon(stub_test_leg(schedule, long, selection)[0])
      let expected = @curvebase.Index::fixing(
        endpoint,
        FloatingRateCoupon::fixingDate(coupon),
      )
      @testkit.assert_golden(
        IborCoupon::indexFixing(coupon),
        expected,
        atol=1.0e-14,
        rtol=0.0,
      )
    }
    let end = long.maturity_date(start)
    let schedule = stub_test_schedule(
      [start, end],
      @curvebase.Index::fixing_calendar(long),
      [true],
    )
    let default_leg = IborLeg::new(schedule, long)
      .with_notional(1.0)
      .with_indexed_coupons()
      .build()
    let configured_leg = stub_test_leg(schedule, long, selection)
    assert_true(as_stub_ibor_coupon(configured_leg[0]) is None)
    guard as_ibor_coupon(default_leg[0]) is Some(default_coupon) else {
      fail("expected default Ibor coupon")
    }
    guard as_ibor_coupon(configured_leg[0]) is Some(configured_coupon) else {
      fail("expected configured Ibor coupon")
    }
    @testkit.assert_golden(
      @core.Coupon::rate(default_coupon),
      @core.Coupon::rate(configured_coupon),
      atol=1.0e-14,
      rtol=0.0,
    )
  })
}

///|
test "cashflows.cpp::testFinalAndLongIborStubCoupons" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 5, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.NewZealand::new()),
    )
    let one = @ibor.Bkbm1M::new(forwarding=stub_test_curve(today, 0.01)).as_ibor_index()
    let three = @ibor.Bkbm3M::new(forwarding=stub_test_curve(today, 0.03)).as_ibor_index()
    let six = @ibor.Bkbm6M::new(forwarding=stub_test_curve(today, 0.06)).as_ibor_index()
    let start = @time.Date::new(2026, 5, 29)
    let middle = @time.Date::new(2026, 8, 31)
    let end = @time.Date::new(2026, 10, 30)
    let final_schedule = stub_test_schedule(
      [start, middle, end],
      calendar,
      [true, false],
      rule=@time.Forward,
    )
    let final_selection = StubIndexSelection::new(Interpolated, [
      Some(one),
      Some(three),
    ])
    let final_leg = stub_test_leg(final_schedule, three, final_selection)
    assert_true(as_stub_ibor_coupon(final_leg[0]) is None)
    let final_coupon = stub_test_coupon(final_leg[1])
    assert_stub_interpolation(
      final_coupon,
      @core.Coupon::accrual_start_date(final_coupon),
      @core.Coupon::accrual_end_date(final_coupon),
      one,
      three,
    )
    let long_schedule = stub_test_schedule([start, end], calendar, [false])
    let long_selection = StubIndexSelection::new(Interpolated, [
      Some(three),
      Some(six),
    ])
    let long_coupon = stub_test_coupon(
      stub_test_leg(long_schedule, three, long_selection)[0],
    )
    assert_stub_interpolation(long_coupon, start, end, three, six)
  })
}

///|
test "cashflows.cpp::testIborStubCouponHistoricalFixingsAndRelinking" {
  @observe.with_saved_settings(() => {
    let fixing = @time.Date::new(2026, 5, 29)
    let end = @time.Date::new(2026, 8, 28)
    let short_curve = stub_test_curve(fixing, 0.02)
    let short = @ibor.Bkbm2M::new(forwarding=short_curve).as_ibor_index()
    let long = @ibor.Bkbm3M::new(forwarding=stub_test_curve(fixing, 0.04)).as_ibor_index()
    let selection = StubIndexSelection::new(Interpolated, [
      Some(short),
      Some(long),
    ])
    let schedule = stub_test_schedule(
      [fixing, end],
      @curvebase.Index::fixing_calendar(long),
      [false],
    )
    let coupon = stub_test_coupon(stub_test_leg(schedule, long, selection)[0])
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 5, 27)))
    let initial = @core.Coupon::rate(coupon)
    let flag = @observe.Node::new()
    flag.register_with(@observe.Observable::node(coupon))
    let before = flag.verify()
    let updated : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      fixing,
      0.03,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    short_curve.link_to(Some(updated))
    assert_true(flag.verify() > before)
    assert_true((@core.Coupon::rate(coupon) - initial).abs() > 1.0e-6)
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 6, 1)))
    defer @curvebase.Index::clear_fixings(short)
    defer @curvebase.Index::clear_fixings(long)
    @curvebase.Index::add_fixing(short, fixing, 0.05)
    @curvebase.Index::add_fixing(long, fixing, 0.08)
    let short_end = short.maturity_date(fixing)
    let weight = end.days_since(short_end).to_double() /
      long.maturity_date(fixing).days_since(short_end).to_double()
    @testkit.assert_golden(
      IborCoupon::indexFixing(coupon),
      0.05 + (0.08 - 0.05) * weight,
      atol=1.0e-14,
      rtol=0.0,
    )
  })
}

///|
test "cashflows.cpp::testIborStubCouponHasFixedUsesSelectedIndices" {
  @observe.with_saved_settings(() => {
    let fixing = @time.Date::new(2026, 5, 29)
    let end = @time.Date::new(2026, 8, 28)
    @observe.Settings::set(
      evaluation_date=Some(fixing),
      enforces_todays_historic_fixings=false,
    )
    let short = @ibor.Bkbm2M::new(forwarding=stub_test_curve(fixing, 0.02)).as_ibor_index()
    let long = @ibor.Bkbm3M::new(forwarding=stub_test_curve(fixing, 0.04)).as_ibor_index()
    let selection = StubIndexSelection::new(Interpolated, [
      Some(short),
      Some(long),
    ])
    let schedule = stub_test_schedule(
      [fixing, end],
      @curvebase.Index::fixing_calendar(long),
      [false],
    )
    let coupon = stub_test_coupon(stub_test_leg(schedule, long, selection)[0])
    assert_true(FloatingRateCoupon::fixingDate(coupon) == fixing)
    assert_false(IborCoupon::hasFixed(coupon))
    defer @curvebase.Index::clear_fixings(short)
    defer @curvebase.Index::clear_fixings(long)
    @curvebase.Index::add_fixing(long, fixing, 0.08)
    let as_ibor : &IborCoupon = coupon
    assert_false(IborCoupon::hasFixed(as_ibor))
    @curvebase.Index::add_fixing(short, fixing, 0.05)
    assert_true(IborCoupon::hasFixed(as_ibor))
    let short_end = short.maturity_date(fixing)
    let weight = end.days_since(short_end).to_double() /
      long.maturity_date(fixing).days_since(short_end).to_double()
    @testkit.assert_golden(
      IborCoupon::indexFixing(coupon),
      0.05 + (0.08 - 0.05) * weight,
      atol=1.0e-14,
      rtol=0.0,
    )
  })
}
