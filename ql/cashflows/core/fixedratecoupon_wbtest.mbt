///|
test "fixed-rate leg uses the first-period rules for a single stub" {
  let january = @time.Date::new(2025, 1, 1)
  let april = @time.Date::new(2025, 4, 1)
  let july = @time.Date::new(2025, 7, 1)
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let schedule = @schedules.Schedule::from_dates(
    [april, july],
    calendar~,
    tenor=@time.Period::new(6, @time.Months),
    is_regular=[false],
    end_of_month=false,
  )
  let actual360 = @daycounters.Actual360::new().to_day_counter()
  let flows = FixedRateLeg::new(schedule)
    .with_notional(100.0)
    .with_coupon_rate(0.05, actual360)
    .with_last_period_day_counter(
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    .build()
  assert_eq(flows.length(), 1)
  guard flows[0].as_coupon() is Some(coupon) else { fail("expected coupon") }
  assert_eq(coupon.reference_period_start(), january)
  assert_eq(coupon.reference_period_end(), july)
  assert_true(coupon.day_counter().equal(actual360))
}

///|
test "fixed-rate leg projects the last reference date and owns its configuration" {
  let january = @time.Date::new(2025, 1, 1)
  let july = @time.Date::new(2025, 7, 1)
  let october = @time.Date::new(2025, 10, 1)
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let schedule = @schedules.Schedule::from_dates(
    [january, july, october],
    calendar~,
    tenor=@time.Period::new(6, @time.Months),
    end_of_month=false,
  )
  let dc = @daycounters.Actual360::new().to_day_counter()
  let notionals = [100.0]
  let rates = [
    @curvebase.InterestRate::from_rate(
      0.05,
      dc,
      @curvebase.Simple,
      @time.Annual,
    ),
  ]
  let period = @time.Period::new(5, @time.Days)
  let builder = FixedRateLeg::new(schedule)
    .with_notionals(notionals)
    .with_interest_rates(rates)
    .with_ex_coupon_period(period, calendar, @time.Unadjusted)
  notionals[0] = 200.0
  rates[0] = @curvebase.InterestRate::from_rate(
    0.08,
    dc,
    @curvebase.Simple,
    @time.Annual,
  )
  period.mul_assign(2)
  let flows = builder.build()
  assert_eq(flows.length(), 2)
  guard flows[1].as_coupon() is Some(coupon) else { fail("expected coupon") }
  assert_eq(coupon.reference_period_end(), @time.Date::new(2026, 1, 1))
  assert_eq(coupon.nominal(), 100.0)
  assert_eq(coupon.rate(), 0.05)
  assert_eq(coupon.ex_coupon_date(), october.sub_days(5))
}
