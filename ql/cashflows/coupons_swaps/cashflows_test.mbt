// Ported from QuantLib v1.44 test-suite/cashflows.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009, 2012 StatPro Italia srl
// Copyright (C) 2026 Kyrylo Protsenko

///|
test "cashflows.cpp::testSettings" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2021, 3, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let leg : Array[&@core.CashFlow] = []
    for days in 0..<3 {
      leg.push(@core.SimpleCashFlow::new(1.0, today.add_days(days)))
    }
    let dates = [(0, 0), (0, 1), (1, 0), (1, 1), (1, 2), (2, 1), (2, 2), (2, 3)]
    let exclude = [false, false, true, false, false, true, false, false]
    let include = [true, false, true, true, false, true, true, false]
    let override_today = [false, false, true, true, false, true, true, false]
    for
      (include_reference, include_today, expected) in [
        (false, None, exclude),
        (false, Some(false), exclude),
        (true, None, include),
        (true, Some(true), include),
        (true, Some(false), override_today),
      ] {
      @observe.Settings::set(
        include_reference_date_events=include_reference,
        include_todays_cash_flows=include_today,
      )
      for i, dates_pair in dates {
        let (flow_index, reference_offset) = dates_pair
        let occurred = @core.CashFlow::has_occurred(
          leg[flow_index],
          ref_date=today.add_days(reference_offset),
        )
        assert_eq(!occurred, expected[i])
      }
    }
    let no_discount = @curvebase.InterestRate::from_rate(
      0.0,
      @daycounters.Actual365Fixed::new().to_day_counter(),
      @curvebase.Continuous,
      @time.Annual,
    )
    for
      (include_today, include_reference, expected) in [
        (None, false, 2.0),
        (None, true, 3.0),
        (Some(false), false, 2.0),
        (Some(false), true, 2.0),
      ] {
      @observe.Settings::set(include_todays_cash_flows=include_today)
      let npv = @core.CashFlows::npv_at_yield(
        leg,
        no_discount,
        include_settlement_date_flows=Some(include_reference),
        settlement_date=today,
      )
      @testkit.assert_golden(npv, expected, atol=1.0e-6, rtol=0.0)
    }
  })
}

///|
test "cashflows.cpp::testPartialScheduleLegConstruction" {
  @observe.with_saved_settings(() => {
    let start = @time.Date::new(2017, 9, 15)
    let end = @time.Date::new(2020, 9, 30)
    let first_end = @time.Date::new(2017, 9, 25)
    let last_start = @time.Date::new(2020, 9, 25)
    let first_ref = @time.Date::new(2017, 3, 25)
    let last_ref = @time.Date::new(2021, 3, 25)
    let tenor = @time.Period::new(6, @time.Months)
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let schedule = @schedules.MakeSchedule::new()
      .from(start)
      .to(end)
      .with_next_to_last_date(last_start)
      .with_frequency(@time.Semiannual)
      .backwards()
      .build()
    let with_metadata = @schedules.Schedule::from_dates(
      schedule.dates()[:],
      calendar~,
      convention=@time.Unadjusted,
      termination_date_convention=@time.Unadjusted,
      tenor~,
      end_of_month=schedule.end_of_month(),
      is_regular=schedule.regularity()[:],
    )
    let dates_only = @schedules.Schedule::from_dates(schedule.dates()[:])
    let day_counter = @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter()
    let index = @ibor.USDLibor::new(@time.Period::new(3, @time.Months)).as_ibor_index()
    for
      (schedule, expected_start, expected_end) in [
        (schedule, first_ref, last_ref),
        (with_metadata, first_ref, last_ref),
        (dates_only, start, end),
      ] {
      let fixed = @core.FixedRateLeg::new(schedule)
        .with_notional(100.0)
        .with_coupon_rate(0.01, day_counter)
        .build()
      let floating = IborLeg::new(schedule, index)
        .with_notional(100.0)
        .with_payment_day_counter(day_counter)
        .build()
      for leg in [fixed, floating] {
        guard @core.CashFlow::as_coupon(leg[0]) is Some(first) else {
          fail("expected first coupon")
        }
        guard @core.CashFlow::as_coupon(leg[leg.length() - 1]) is Some(last) else {
          fail("expected last coupon")
        }
        assert_eq(@core.Coupon::reference_period_start(first), expected_start)
        assert_eq(@core.Coupon::reference_period_end(first), first_end)
        assert_eq(@core.Coupon::reference_period_start(last), last_start)
        assert_eq(@core.Coupon::reference_period_end(last), expected_end)
      }
      assert_true(as_floating_rate_coupon(floating[0]) is Some(_))
      assert_true(
        as_floating_rate_coupon(floating[floating.length() - 1]) is Some(_),
      )
    }
  })
}

///|
fn cashflows_test_ibor_coupon(
  index : @indexes.IborIndex,
  fixing_date : @time.Date,
) -> IborCouponBase raise @base.QlError {
  let start_date = @indexes.InterestRateIndex::value_date(index, fixing_date)
  let end_date = @indexes.InterestRateIndex::maturity_date(index, start_date)
  let coupon = IborCouponBase::new(
    end_date,
    100.0,
    start_date,
    end_date,
    @indexes.InterestRateIndex::fixing_days(index),
    index,
  )
  FloatingRateCoupon::setPricer(coupon, BlackIborCouponPricer::new())
  coupon
}

///|
test "cashflows.cpp::testFixedIborCouponWithoutForecastCurve" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2021, 3, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let index = @ibor.USDLibor::new(@time.Period::new(6, @time.Months)).as_ibor_index()
    let fixing_date = @indexes.InterestRateIndex::fixing_calendar(index).advance(
      today,
      -2,
      @time.Months,
    )
    let past_fixing = 0.01
    @curvebase.Index::add_fixing(index, fixing_date, past_fixing)
    let start_date = @indexes.InterestRateIndex::value_date(index, fixing_date)
    let end_date = @indexes.InterestRateIndex::maturity_date(index, start_date)
    let coupon = IborCouponBase::new(
      end_date,
      100.0,
      start_date,
      end_date,
      @indexes.InterestRateIndex::fixing_days(index),
      index,
    )
    FloatingRateCoupon::setPricer(coupon, BlackIborCouponPricer::new())
    let amount = @core.CashFlow::amount(coupon)
    let expected = past_fixing *
      @core.Coupon::nominal(coupon) *
      @core.Coupon::accrual_period(coupon)
    assert_true(amount - expected < 1.0e-8 && expected - amount < 1.0e-8)
  })
}

///|
test "cashflows.cpp::testIborCouponKnowsWhenitHasFixed" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2021, 3, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let index = @ibor.Euribor3M::new().as_ibor_index()
    let calendar = @indexes.InterestRateIndex::fixing_calendar(index)
    let past_date = calendar.advance(today, -1, @time.Days)
    let past_coupon = cashflows_test_ibor_coupon(index, past_date)
    @curvebase.Index::clear_fixings(index)
    assert_true(IborCoupon::hasFixed(past_coupon))
    let past_rate : Result[Double, @base.QlError] = Ok(
      FloatingRateCoupon::rate(past_coupon),
    ) catch {
      error => Err(error)
    }
    assert_true(past_rate is Err(_))

    @observe.Settings::set(enforces_todays_historic_fixings=false)
    let today_coupon = cashflows_test_ibor_coupon(index, today)
    @curvebase.Index::clear_fixings(index)
    assert_false(IborCoupon::hasFixed(today_coupon))

    @curvebase.Index::add_fixing(
      index,
      IborCoupon::fixingDate(today_coupon),
      0.01,
    )
    assert_true(IborCoupon::hasFixed(today_coupon))

    @observe.Settings::set(enforces_todays_historic_fixings=true)
    let enforced_today_coupon = cashflows_test_ibor_coupon(index, today)
    @curvebase.Index::clear_fixings(index)
    assert_true(IborCoupon::hasFixed(enforced_today_coupon))
    let enforced_rate : Result[Double, @base.QlError] = Ok(
      FloatingRateCoupon::rate(enforced_today_coupon),
    ) catch {
      error => Err(error)
    }
    assert_true(enforced_rate is Err(_))

    let future_date = calendar.advance(today, 1, @time.Days)
    let future_coupon = cashflows_test_ibor_coupon(index, future_date)
    assert_false(IborCoupon::hasFixed(future_coupon))
  })
}

///|
test "cashflows.cpp::testNullFixingDays" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2021, 3, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let index = @ibor.USDLibor::new(@time.Period::new(6, @time.Months)).as_ibor_index()
    let schedule = @schedules.MakeSchedule::new()
      .from(today.sub_period(@time.Period::new(2, @time.Months)))
      .to(today.add_period(@time.Period::new(4, @time.Months)))
      .with_frequency(@time.Semiannual)
      .with_calendar(calendar)
      .with_convention(@time.Following)
      .backwards()
      .build()
    let leg = IborLeg::new(schedule, index)
      .with_notional(100.0)
      .with_fixing_days(@base.null())
      .build()
    assert_true(leg.length() > 0)
  })
}

///|
test "cashflows.cpp::testDefaultSettlementDate" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2021, 3, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let schedule = @schedules.MakeSchedule::new()
      .from(today.sub_period(@time.Period::new(2, @time.Months)))
      .to(today.add_period(@time.Period::new(4, @time.Months)))
      .with_frequency(@time.Semiannual)
      .with_calendar(calendar)
      .with_convention(@time.Unadjusted)
      .backwards()
      .build()
    let leg = @core.FixedRateLeg::new(schedule)
      .with_notional(100.0)
      .with_coupon_rate(0.03, @daycounters.Actual360::new().to_day_counter())
      .with_payment_calendar(calendar)
      .with_payment_adjustment(@time.Following)
      .build()
    assert_true(
      @core.CashFlows::accruedPeriod(
        leg,
        include_settlement_date_flows=Some(false),
      ) !=
      0.0,
    )
    assert_true(
      @core.CashFlows::accruedDays(
        leg,
        include_settlement_date_flows=Some(false),
      ) !=
      0,
    )
    assert_true(
      @core.CashFlows::accruedAmount(
        leg,
        include_settlement_date_flows=Some(false),
      ) !=
      0.0,
    )
  })
}

///|
fn cashflows_test_check_ex_coupon_dates(
  leg : @core.Leg,
  use_ex_coupon : Bool,
  period : @time.Period,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
) -> Unit raise {
  for cashflow in leg {
    let coupon = match @core.CashFlow::as_coupon(cashflow) {
      Some(value) => value
      None => @base.ql_fail("expected coupon in leg")
    }
    let expected = if use_ex_coupon {
      calendar.advance(
        @core.Coupon::accrual_end_date(coupon),
        -period.length(),
        period.units(),
        convention~,
      )
    } else {
      @base.null()
    }
    let actual = @core.CashFlow::ex_coupon_date(cashflow)
    @base.ql_require(
      actual == expected,
      "wrong ex-coupon date: got " +
      Show::to_string(actual) +
      ", expected " +
      Show::to_string(expected),
    )
  }
}

///|
test "cashflows.cpp::testExCouponDates" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2021, 3, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let target = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let null_calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let schedule = @schedules.MakeSchedule::new()
      .from(today)
      .to(today.add_period(@time.Period::new(5, @time.Years)))
      .with_frequency(@time.Monthly)
      .with_calendar(target)
      .with_convention(@time.Following)
      .build()
    let fixed_day_counter = @daycounters.Actual360::new().to_day_counter()
    let fixed_leg = @core.FixedRateLeg::new(schedule)
      .with_notional(100.0)
      .with_coupon_rate(0.03, fixed_day_counter)
      .build()
    cashflows_test_check_ex_coupon_dates(
      fixed_leg,
      false,
      @time.Period::new(0, @time.Days),
      null_calendar,
      @time.Unadjusted,
    )
    let index = @ibor.Euribor3M::new().as_ibor_index()
    let plain_ibor_leg = IborLeg::new(schedule, index)
      .with_notional(100.0)
      .build()
    cashflows_test_check_ex_coupon_dates(
      plain_ibor_leg,
      false,
      @time.Period::new(0, @time.Days),
      null_calendar,
      @time.Unadjusted,
    )
    let two_calendar_days = @time.Period::new(2, @time.Days)
    let fixed_calendar_ex_coupon_leg = @core.FixedRateLeg::new(schedule)
      .with_notional(100.0)
      .with_coupon_rate(0.03, fixed_day_counter)
      .with_ex_coupon_period(
        two_calendar_days,
        null_calendar,
        @time.Unadjusted,
        end_of_month=false,
      )
      .build()
    cashflows_test_check_ex_coupon_dates(
      fixed_calendar_ex_coupon_leg,
      true,
      two_calendar_days,
      null_calendar,
      @time.Unadjusted,
    )
    let ibor_calendar_ex_coupon_leg = IborLeg::new(schedule, index)
      .with_notional(100.0)
      .with_ex_coupon_period(
        two_calendar_days,
        null_calendar,
        @time.Unadjusted,
        end_of_month=false,
      )
      .build()
    cashflows_test_check_ex_coupon_dates(
      ibor_calendar_ex_coupon_leg,
      true,
      two_calendar_days,
      null_calendar,
      @time.Unadjusted,
    )
    let fixed_business_ex_coupon_leg = @core.FixedRateLeg::new(schedule)
      .with_notional(100.0)
      .with_coupon_rate(0.03, fixed_day_counter)
      .with_ex_coupon_period(
        two_calendar_days,
        target,
        @time.Preceding,
        end_of_month=false,
      )
      .build()
    cashflows_test_check_ex_coupon_dates(
      fixed_business_ex_coupon_leg,
      true,
      two_calendar_days,
      target,
      @time.Preceding,
    )
    let ibor_business_ex_coupon_leg = IborLeg::new(schedule, index)
      .with_notional(100.0)
      .with_ex_coupon_period(
        two_calendar_days,
        target,
        @time.Preceding,
        end_of_month=false,
      )
      .build()
    cashflows_test_check_ex_coupon_dates(
      ibor_business_ex_coupon_leg,
      true,
      two_calendar_days,
      target,
      @time.Preceding,
    )
  })
}

///|
test "cashflows.cpp::testAccessViolation" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2010, 4, 7)))
    let index = @ibor.USDLibor::new(@time.Period::new(3, @time.Months)).as_ibor_index()
    let coupon = FloatingRateCouponBase::new(
      @time.Date::new(2013, 12, 20),
      100.0,
      @time.Date::new(2013, 9, 20),
      @time.Date::new(2013, 12, 20),
      2,
      index,
      spread=0.000115,
    )
    FloatingRateCoupon::setPricer(coupon, BlackIborCouponPricer::new())
    let result : Result[Double, @base.QlError] = Ok(
      @core.CashFlow::amount(coupon),
    ) catch {
      error => Err(error)
    }
    assert_true(result is Err(_))
  })
}

///|
test "cashflows.cpp::testIrregularFirstCouponReferenceDatesAtEndOfMonth" {
  let schedule = @schedules.MakeSchedule::new()
    .from(@time.Date::new(2017, 1, 17))
    .to(@time.Date::new(2018, 2, 28))
    .with_frequency(@time.Semiannual)
    .with_convention(@time.Unadjusted)
    .end_of_month()
    .backwards()
    .build()
  let leg = @core.FixedRateLeg::new(schedule)
    .with_notional(100.0)
    .with_coupon_rate(0.01, @daycounters.Actual360::new().to_day_counter())
    .build()
  let first = match @core.CashFlow::as_coupon(leg[0]) {
    Some(coupon) => coupon
    None => @base.ql_fail("expected coupon in fixed leg")
  }
  assert_eq(
    @core.Coupon::reference_period_start(first),
    @time.Date::new(2016, 8, 31),
  )
}

///|
test "cashflows.cpp::testIrregularFirstCouponReferenceDatesAtEndOfCalendarMonth" {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedStates::new(
        market=@calendars.UnitedStatesMarket::GovernmentBond,
      ),
    ),
  )
  let schedule = @schedules.MakeSchedule::new()
    .with_calendar(calendar)
    .from(@time.Date::new(2017, 9, 30))
    .to(@time.Date::new(2022, 9, 30))
    .with_tenor(@time.Period::new(6, @time.Months))
    .with_convention(@time.Unadjusted)
    .with_termination_date_convention(@time.Unadjusted)
    .with_first_date(@time.Date::new(2018, 3, 31))
    .with_next_to_last_date(@time.Date::new(2022, 3, 31))
    .end_of_month()
    .backwards()
    .build()
  let leg = @core.FixedRateLeg::new(schedule)
    .with_notional(100.0)
    .with_coupon_rate(
      0.01875,
      @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter(),
    )
    .build()
  let first = match @core.CashFlow::as_coupon(leg[0]) {
    Some(coupon) => coupon
    None => @base.ql_fail("expected coupon in fixed leg")
  }
  assert_eq(
    @core.Coupon::reference_period_start(first),
    @time.Date::new(2017, 9, 30),
  )
  @testkit.assert_golden(
    @core.CashFlow::amount(leg[0]),
    0.9375,
    atol=0.0001,
    rtol=0.0,
  )
}

///|
test "cashflows.cpp::testIrregularLastCouponReferenceDatesAtEndOfMonth" {
  let schedule = @schedules.MakeSchedule::new()
    .from(@time.Date::new(2017, 1, 17))
    .to(@time.Date::new(2018, 9, 15))
    .with_next_to_last_date(@time.Date::new(2018, 2, 28))
    .with_frequency(@time.Semiannual)
    .with_convention(@time.Unadjusted)
    .end_of_month()
    .backwards()
    .build()
  let leg = @core.FixedRateLeg::new(schedule)
    .with_notional(100.0)
    .with_coupon_rate(0.01, @daycounters.Actual360::new().to_day_counter())
    .build()
  let last = match @core.CashFlow::as_coupon(leg[leg.length() - 1]) {
    Some(coupon) => coupon
    None => @base.ql_fail("expected coupon in fixed leg")
  }
  assert_eq(
    @core.Coupon::reference_period_end(last),
    @time.Date::new(2018, 8, 31),
  )
}
