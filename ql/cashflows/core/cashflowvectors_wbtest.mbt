///|
test "floating legs pass period inputs to coupon factories" {
  let january = @time.Date::new(2025, 1, 1)
  let april = @time.Date::new(2025, 4, 1)
  let july = @time.Date::new(2025, 7, 1)
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let schedule = @schedules.Schedule::from_dates(
    [january, april, july],
    calendar~,
    tenor=@time.Period::new(3, @time.Months),
  )
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let factory_routes = []
  let captured_fixing_days = []
  let captured_dates = []
  let make_coupon = fn(spec : FloatingCouponSpec) -> &Coupon raise {
    factory_routes.push(0)
    captured_fixing_days.push(spec.fixing_days)
    captured_dates.push(spec.payment_date)
    let coupon : &Coupon = FixedRateCoupon::new(
      spec.payment_date,
      spec.nominal,
      spec.spread,
      spec.payment_day_counter,
      spec.accrual_start_date,
      spec.accrual_end_date,
      reference_period_start=spec.reference_period_start,
      reference_period_end=spec.reference_period_end,
      ex_coupon_date=spec.ex_coupon_date,
    )
    coupon
  }
  let make_capped_coupon = fn(spec : FloatingCouponSpec) -> &Coupon raise {
    factory_routes.push(1)
    captured_fixing_days.push(spec.fixing_days)
    captured_dates.push(spec.payment_date)
    let coupon : &Coupon = FixedRateCoupon::new(
      spec.payment_date,
      spec.nominal,
      spec.cap,
      spec.payment_day_counter,
      spec.accrual_start_date,
      spec.accrual_end_date,
      reference_period_start=spec.reference_period_start,
      reference_period_end=spec.reference_period_end,
    )
    coupon
  }
  let leg = floating_leg(
    schedule,
    [100.0],
    fn() { 2 },
    day_counter,
    @time.Unadjusted,
    [],
    [1.0, 1.0],
    [0.01],
    [0.04, @base.null()],
    [],
    false,
    false,
    make_coupon,
    make_capped_coupon,
  )
  assert_eq(leg.length(), 2)
  assert_eq(factory_routes, [1, 0])
  assert_eq(captured_fixing_days, [2, 2])
  assert_eq(captured_dates, [april, july])
}

///|
test "floating digital legs pass option terms to the digital factory" {
  let january = @time.Date::new(2025, 1, 1)
  let april = @time.Date::new(2025, 4, 1)
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let schedule = @schedules.Schedule::from_dates(
    [january, april],
    calendar~,
    tenor=@time.Period::new(3, @time.Months),
  )
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let mut seen_call_strike = @base.null()
  let mut seen_naked = false
  let make_underlying = fn(spec : FloatingCouponSpec) -> &Coupon raise {
    let coupon : &Coupon = FixedRateCoupon::new(
      spec.payment_date,
      spec.nominal,
      spec.spread,
      spec.payment_day_counter,
      spec.accrual_start_date,
      spec.accrual_end_date,
    )
    coupon
  }
  let make_digital = fn(spec : DigitalCouponSpec) -> &Coupon raise {
    assert_true(spec.call_position == @valuation.Position::Long)
    assert_true(spec.put_position == @valuation.Position::Short)
    seen_call_strike = spec.call_strike
    seen_naked = spec.naked_option
    spec.underlying
  }
  let leg = floating_digital_leg(
    schedule,
    [100.0],
    fn() { 2 },
    day_counter,
    @time.Unadjusted,
    [],
    [1.0],
    [0.01],
    false,
    [0.05],
    @valuation.Position::Long,
    true,
    [2.0],
    [0.03],
    @valuation.Position::Short,
    false,
    [3.0],
    DigitalReplication::new(),
    make_underlying,
    make_digital,
    naked_option=true,
  )
  assert_eq(leg.length(), 1)
  assert_eq(seen_call_strike, 0.05)
  assert_true(seen_naked)
}

///|
priv suberror FactoryError {
  MissingFixing(@time.Date)
}

///|
test "floating leg propagates a downstream factory error" {
  let start = @time.Date::new(2025, 1, 1)
  let end = @time.Date::new(2025, 4, 1)
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let schedule = @schedules.Schedule::from_dates([start, end], calendar~)
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let result = Ok(
    floating_leg(
      schedule,
      [100.0],
      fn() { 2 },
      day_counter,
      @time.Unadjusted,
      [],
      [],
      [],
      [],
      [],
      false,
      false,
      fn(spec) -> &Coupon raise {
        raise FactoryError::MissingFixing(spec.accrual_start_date)
      },
      fn(_) -> &Coupon raise { fail("unexpected capped coupon") },
    ),
  ) catch {
    error => Err(error)
  }
  match result {
    Err(FactoryError::MissingFixing(date)) => assert_eq(date, start)
    _ => fail("expected the factory's missing fixing error")
  }
}

///|
test "effective fixed rate preserves the sign of a zero bound" {
  let floored = effective_fixed_rate([0.0], [], [-0.0], 0)
  let capped = effective_fixed_rate([0.0], [-0.0], [], 0)
  assert_true(1.0 / floored < 0.0)
  assert_true(1.0 / capped < 0.0)
}

///|
test "floating leg rejects vectors longer than the schedule" {
  let date1 = @time.Date::new(2025, 1, 1)
  let date2 = @time.Date::new(2025, 4, 1)
  let schedule = @schedules.Schedule::from_dates(
    [date1, date2],
    tenor=@time.Period::new(3, @time.Months),
  )
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let result = Ok(
    floating_leg(
      schedule,
      [100.0, 200.0],
      fn() { 2 },
      day_counter,
      @time.Unadjusted,
      [],
      [],
      [],
      [],
      [],
      false,
      false,
      fn(_spec) -> &Coupon raise { abort("factory must not run") },
      fn(_spec) -> &Coupon raise { abort("factory must not run") },
    ),
  ) catch {
    error => Err(error)
  }
  match result {
    Err(@base.QlError::Requirement(message)) =>
      assert_eq(message, "too many nominals (2), only 1 required")
    _ => fail("expected a notional length requirement")
  }
}
