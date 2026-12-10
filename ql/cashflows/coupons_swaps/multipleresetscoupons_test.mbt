// Ported from QuantLib v1.44 test-suite/multipleresetscoupons.cpp.

///|
fn multiple_resets_test_vars() -> (
  @time.Date,
  @time.Calendar,
  @time.DayCounter,
  @indexes.IborIndex,
) raise @base.QlError {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let today = calendar.adjust(@time.Date::new(2021, 3, 15))
  @observe.Settings::set(evaluation_date=Some(today))
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.007, day_counter,
  )
  let curve_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  curve_handle.link_to(Some(curve))
  let index = @ibor.Euribor1M::new(forwarding=curve_handle).as_ibor_index()
  @curvebase.Index::add_fixing(index, @time.Date::new(2021, 1, 13), 0.0077)
  @curvebase.Index::add_fixing(index, @time.Date::new(2021, 2, 11), 0.0075)
  @curvebase.Index::add_fixing(index, @time.Date::new(2021, 3, 11), 0.0073)
  (today, calendar, day_counter, index)
}

///|
fn multiple_resets_test_schedule(
  index : @indexes.IborIndex,
  start : @time.Date,
  end : @time.Date,
) -> @schedules.Schedule raise @base.QlError {
  @schedules.MakeSchedule::new()
  .from(start)
  .to(end)
  .with_tenor(@indexes.InterestRateIndex::tenor(index))
  .with_calendar(@indexes.InterestRateIndex::fixing_calendar(index))
  .with_convention(index.business_day_convention())
  .build()
}

///|
test "multipleresetscoupons.cpp::testCompoundedCouponWithMultipleResets" {
  @observe.with_saved_settings(() => {
    let (today, calendar, _, index) = multiple_resets_test_vars()
    let start = today.sub_period(@time.Period::new(2, @time.Months))
    let end = start.add_period(@time.Period::new(6, @time.Months))
    let spread = 0.001
    let schedule = multiple_resets_test_schedule(index, start, end)
    let ibor_leg = IborLeg::new(schedule, index)
      .with_notional(1.0)
      .with_spread(spread)
      .with_ex_coupon_period(
        @time.Period::new(2, @time.Days),
        calendar,
        @time.ModifiedFollowing,
      )
      .with_payment_lag(1)
      .with_fixing_days(@indexes.InterestRateIndex::fixing_days(index))
      .build()
    let payment_date = calendar.advance(schedule.back(), 1, @time.Days)
    let ex_coupon_date = calendar.advance(
      payment_date,
      -2,
      @time.Days,
      convention=@time.ModifiedFollowing,
    )
    let coupon = MultipleResetsCouponBase::new(
      payment_date,
      1.0,
      schedule,
      @indexes.InterestRateIndex::fixing_days(index),
      index,
      rate_spread=spread,
      ex_coupon_date~,
    )
    FloatingRateCoupon::setPricer(
      coupon,
      CompoundingMultipleResetsPricer::new(),
    )
    let actual_payment = @core.CashFlow::amount(coupon)
    let mut compound = 1.0
    for cashflow in ibor_leg {
      let ibor_coupon = match as_ibor_coupon(cashflow) {
        Some(value) => value
        None => @base.ql_fail("expected IborCoupon")
      }
      let year_fraction = @core.Coupon::accrual_period(ibor_coupon)
      let fixing = @curvebase.Index::fixing(
        index,
        IborCoupon::fixingDate(ibor_coupon),
      )
      compound *= 1.0 +
        year_fraction * (fixing + FloatingRateCoupon::spread(ibor_coupon))
    }
    let expected_payment = compound - 1.0
    let payment_difference = actual_payment - expected_payment
    assert_true(
      (if payment_difference >= 0.0 {
        payment_difference
      } else {
        -payment_difference
      }) <=
      1.0e-14,
    )
  })
}

///|
test "multipleresetscoupons.cpp::testAveragedCouponWithMultipleResets" {
  @observe.with_saved_settings(() => {
    let (today, calendar, _, index) = multiple_resets_test_vars()
    let start = today.sub_period(@time.Period::new(2, @time.Months))
    let end = start.add_period(@time.Period::new(6, @time.Months))
    let spread = 0.001
    let schedule = multiple_resets_test_schedule(index, start, end)
    let ibor_leg = IborLeg::new(schedule, index)
      .with_notional(1.0)
      .with_spread(spread)
      .with_ex_coupon_period(
        @time.Period::new(2, @time.Days),
        calendar,
        @time.ModifiedFollowing,
      )
      .with_payment_lag(1)
      .with_fixing_days(@indexes.InterestRateIndex::fixing_days(index))
      .build()
    let payment_date = calendar.advance(schedule.back(), 1, @time.Days)
    let coupon = MultipleResetsCouponBase::new(
      payment_date,
      1.0,
      schedule,
      @indexes.InterestRateIndex::fixing_days(index),
      index,
      rate_spread=spread,
    )
    FloatingRateCoupon::setPricer(coupon, AveragingMultipleResetsPricer::new())
    let actual_payment = @core.CashFlow::amount(coupon)
    let mut expected_payment = 0.0
    for cashflow in ibor_leg {
      let ibor_coupon = match as_ibor_coupon(cashflow) {
        Some(value) => value
        None => @base.ql_fail("expected IborCoupon")
      }
      let year_fraction = @core.Coupon::accrual_period(ibor_coupon)
      let fixing = @curvebase.Index::fixing(
        index,
        IborCoupon::fixingDate(ibor_coupon),
      )
      expected_payment += year_fraction *
        (fixing + FloatingRateCoupon::spread(ibor_coupon))
    }
    let payment_difference = actual_payment - expected_payment
    assert_true(
      (if payment_difference >= 0.0 {
        payment_difference
      } else {
        -payment_difference
      }) <=
      1.0e-14,
    )
  })
}

///|
test "multipleresetscoupons.cpp::testExCouponCashFlow" {
  @observe.with_saved_settings(() => {
    let (today, calendar, day_counter, index) = multiple_resets_test_vars()
    let start = calendar.advance(today, -6, @time.Months)
    let end = today
    let schedule = multiple_resets_test_schedule(index, start, end)
    let payment_date = calendar.advance(end, 2, @time.Days)
    let ex_coupon_date = calendar.advance(end, -2, @time.Days)
    let coupon = MultipleResetsCouponBase::new(
      payment_date,
      1.0,
      schedule,
      2,
      index,
      ex_coupon_date~,
    )
    FloatingRateCoupon::setPricer(
      coupon,
      CompoundingMultipleResetsPricer::new(),
    )
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.007, day_counter,
    )
    let npv = @core.CashFlows::npv(
      [coupon],
      curve,
      include_settlement_date_flows=Some(false),
      settlement_date=today,
      npv_date=today,
    )
    assert_true((if npv >= 0.0 { npv } else { -npv }) <= 1.0e-14)
  })
}

///|
test "multipleresetscoupons.cpp::testMultipleResetsLegConsistencyChecks" {
  @observe.with_saved_settings(() => {
    let (today, _, _, index) = multiple_resets_test_vars()
    let start = @time.Date::new(2021, 3, 18)
    let end = @time.Date::new(2031, 3, 18)
    let schedule = multiple_resets_test_schedule(index, start, end)
    let valid_leg = MultipleResetsLeg::new(schedule, index, 6)
      .with_notional(1.0)
      .build()
    let count = valid_leg.length()
    let empty_notionals = MultipleResetsLeg::new(schedule, index, 6)
      .with_notionals([])
      .build() catch {
        _ => []
      }
    assert_eq(empty_notionals.length(), 0)
    let too_many_notionals = MultipleResetsLeg::new(schedule, index, 6)
      .with_notionals(Array::make(count + 1, 1.0))
      .build() catch {
        _ => []
      }
    assert_eq(too_many_notionals.length(), 0)
    let too_many_fixing_days = MultipleResetsLeg::new(schedule, index, 6)
      .with_notional(1.0)
      .with_fixing_days(Array::make(count + 1, 2))
      .build() catch {
        _ => []
      }
    assert_eq(too_many_fixing_days.length(), 0)
    let zero_gearing = MultipleResetsLeg::new(schedule, index, 6)
      .with_notional(1.0)
      .with_gearing(0.0)
      .build() catch {
        _ => []
      }
    assert_eq(zero_gearing.length(), 0)
    let too_many_gearings = MultipleResetsLeg::new(schedule, index, 6)
      .with_notional(1.0)
      .with_gearings(Array::make(count + 1, 1.0))
      .build() catch {
        _ => []
      }
    assert_eq(too_many_gearings.length(), 0)
    let too_many_coupon_spreads = MultipleResetsLeg::new(schedule, index, 6)
      .with_notional(1.0)
      .with_coupon_spreads(Array::make(count + 1, 0.0))
      .build() catch {
        _ => []
      }
    assert_eq(too_many_coupon_spreads.length(), 0)
    let too_many_rate_spreads = MultipleResetsLeg::new(schedule, index, 6)
      .with_notional(1.0)
      .with_rate_spreads(Array::make(count + 1, 0.0))
      .build() catch {
        _ => []
      }
    assert_eq(too_many_rate_spreads.length(), 0)
    ignore(today)
  })
}

///|
test "multipleresetscoupons.cpp::testMultipleResetsLegRegression" {
  @observe.with_saved_settings(() => {
    let (_, calendar, _, index) = multiple_resets_test_vars()
    let schedule = @schedules.MakeSchedule::new()
      .from(@time.Date::new(2024, 8, 1))
      .to(@time.Date::new(2025, 8, 1))
      .with_frequency(@time.Monthly)
      .with_calendar(calendar)
      .build()
    let leg = MultipleResetsLeg::new(schedule, index, 3)
      .with_notional(100.0)
      .build()
    for cashflow in leg {
      let coupon = match as_multiple_resets_coupon(cashflow) {
        Some(value) => value
        None => @base.ql_fail("expected MultipleResetsCoupon")
      }
      assert_eq(MultipleResetsCoupon::fixingDates(coupon).length(), 3)
    }
  })
}
