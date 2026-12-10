// Ported from QuantLib v1.44 test-suite/overnightindexedcoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 StatPro Italia srl

///|
priv struct OvernightCouponTestVars {
  today : @time.Date
  sofr : @indexes.OvernightIndex
  forecast_curve : @observe.Handle[&@yield.YieldTermStructure]
}

///|
fn overnight_coupon_add_fixings(
  index : @indexes.OvernightIndex,
  fixings : ArrayView[(Int32, Int32, Int32, Double)],
) -> Unit raise @base.QlError {
  let dates = []
  let rates = []
  for fixing in fixings {
    let (year, month, day, rate) = fixing
    dates.push(@time.Date::new(year, month, day))
    rates.push(rate)
  }
  @curvebase.Index::add_fixings_from_arrays(index, dates, rates)
}

///|
fn with_overnight_coupon_vars(
  run : (OvernightCouponTestVars) -> Unit raise,
  today~ : @time.Date = @time.Date::new(2021, 11, 23),
) -> Unit raise {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(
      evaluation_date=Some(today),
      enforces_todays_historic_fixings=false,
    )
    let forecast_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    let sofr = @ibor.Sofr::new(forwarding=forecast_curve).as_overnight_index()
    let manager = @curvebase.IndexManager::instance()
    let name = @curvebase.Index::name(sofr)
    let original = if manager.has_history(name) {
      Some(@curvebase.Index::time_series(sofr))
    } else {
      None
    }
    defer (match original {
      Some(history) => manager.set_history(name, history)
      None => @curvebase.Index::clear_fixings(sofr)
    })
    @curvebase.Index::clear_fixings(sofr)
    // Historical SOFR fixings from the upstream CommonVars fixture.
    overnight_coupon_add_fixings(sofr, [
      (2019, 6, 21, 0.0237),
      (2019, 6, 24, 0.0239),
      (2019, 6, 25, 0.0241),
      (2019, 6, 26, 0.0243),
      (2019, 6, 27, 0.0242),
      (2019, 6, 28, 0.025),
      (2019, 7, 1, 0.0242),
      (2019, 7, 2, 0.0251),
      (2019, 7, 3, 0.0256),
      (2019, 7, 5, 0.0259),
      (2019, 7, 8, 0.0248),
      (2019, 7, 9, 0.0245),
      (2019, 7, 10, 0.0246),
      (2019, 7, 11, 0.0241),
      (2019, 7, 12, 0.0236),
      (2019, 7, 15, 0.0246),
      (2019, 7, 16, 0.0247),
      (2019, 7, 17, 0.0247),
      (2019, 7, 18, 0.0246),
      (2019, 7, 19, 0.0241),
      (2019, 7, 22, 0.024),
      (2019, 7, 23, 0.024),
      (2019, 7, 24, 0.0241),
      (2019, 7, 25, 0.0242),
      (2019, 7, 26, 0.0241),
      (2019, 7, 29, 0.024),
      (2019, 7, 30, 0.0239),
      (2019, 7, 31, 0.0255),
      (2019, 8, 1, 0.0219),
      (2019, 8, 2, 0.0219),
      (2019, 8, 5, 0.0213),
      (2021, 10, 18, 0.0008),
      (2021, 10, 19, 0.0009),
      (2021, 10, 20, 0.0008),
      (2021, 10, 21, 0.0010),
      (2021, 10, 22, 0.0012),
      (2021, 10, 25, 0.0011),
      (2021, 10, 26, 0.0013),
      (2021, 10, 27, 0.0012),
      (2021, 10, 28, 0.0012),
      (2021, 10, 29, 0.0008),
      (2021, 11, 1, 0.0009),
      (2021, 11, 2, 0.0010),
      (2021, 11, 3, 0.0011),
      (2021, 11, 4, 0.0014),
      (2021, 11, 5, 0.0013),
      (2021, 11, 8, 0.0011),
      (2021, 11, 9, 0.0009),
      (2021, 11, 10, 0.0008),
      (2021, 11, 12, 0.0007),
      (2021, 11, 15, 0.0008),
      (2021, 11, 16, 0.0008),
      (2021, 11, 17, 0.0007),
      (2021, 11, 18, 0.0009),
      (2021, 11, 19, 0.0010),
      (2021, 11, 22, 0.0009),
    ])
    run({ today, sofr, forecast_curve, })
  })
}

///|
fn OvernightCouponTestVars::link_flat_curve(
  self : OvernightCouponTestVars,
  rate : Double,
) -> Unit raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days_rate(
    0,
    calendar,
    rate,
    @daycounters.Actual360::new().to_day_counter(),
  )
  self.forecast_curve.link_to(Some(curve))
}

///|
fn OvernightCouponTestVars::make_coupon(
  self : OvernightCouponTestVars,
  start_date : @time.Date,
  end_date : @time.Date,
  lookback_days~ : Int32 = @base.null(),
  lockout_days~ : Int32 = 0,
  apply_observation_shift~ : Bool = false,
  telescopic_value_dates~ : Bool = false,
  averaging_method~ : @core.RateAveraging = @core.Compound,
  payment_date? : @time.Date,
  nominal~ : Double = 10000.0,
  day_counter~ : @time.DayCounter = @time.DayCounter::new(),
  rate_computation_start_date~ : @time.Date = @base.null(),
  rate_computation_end_date~ : @time.Date = @base.null(),
  ex_coupon_date~ : @time.Date = @base.null(),
  rounding_precision~ : Int32? = None,
) -> @coupons_swaps.OvernightIndexedCoupon raise @base.QlError {
  @coupons_swaps.OvernightIndexedCoupon::new(
    payment_date.unwrap_or(end_date),
    nominal,
    start_date,
    end_date,
    self.sofr,
    lookback_days~,
    lockout_days~,
    apply_observation_shift~,
    telescopic_value_dates~,
    averaging_method~,
    day_counter~,
    rate_computation_start_date~,
    rate_computation_end_date~,
    ex_coupon_date~,
    rounding_precision~,
  )
}

///|
fn[T] assert_overnight_coupon_error(
  action : () -> T raise @base.QlError,
  message? : String,
) -> Unit raise {
  let result = Ok(action()) catch { error => Err(error) }
  match result {
    Err(error) =>
      if message is Some(expected) {
        let actual = error.message()
        assert_true(
          actual.contains(expected),
          msg="Expected \{expected}, got \{actual}",
        )
      }
    Ok(_) => fail("Expected a QuantLib error")
  }
}

///|
test "overnightindexedcoupon.cpp::testCurrentCouponRate" {
  with_overnight_coupon_vars(vars => {
    vars.link_flat_curve(0.0010)
    let coupon = vars.make_coupon(
      @time.Date::new(2021, 11, 10),
      @time.Date::new(2021, 12, 10),
    )

    // Today's fixing is initially forecast.
    let expected_rate = 0.000926701551
    let expected_amount = 10000.0 * expected_rate * 30.0 / 360.0
    @testkit.assert_golden(
      @core.Coupon::rate(coupon),
      expected_rate,
      atol=1.0e-12,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @core.CashFlow::amount(coupon),
      expected_amount,
      atol=1.0e-8,
      rtol=0.0,
    )

    // The same coupon picks up today's published fixing.
    @curvebase.Index::add_fixing(
      vars.sofr,
      @time.Date::new(2021, 11, 23),
      0.0007,
    )
    let expected_rate = 0.000916700760
    let expected_amount = 10000.0 * expected_rate * 30.0 / 360.0
    @testkit.assert_golden(
      @core.Coupon::rate(coupon),
      expected_rate,
      atol=1.0e-12,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @core.CashFlow::amount(coupon),
      expected_amount,
      atol=1.0e-8,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testFutureCouponRate" {
  with_overnight_coupon_vars(vars => {
    vars.link_flat_curve(0.0010)
    let coupon = vars.make_coupon(
      @time.Date::new(2021, 12, 10),
      @time.Date::new(2022, 1, 10),
    )
    let expected_rate = 0.001000043057
    let expected_amount = 10000.0 * expected_rate * 31.0 / 360.0
    @testkit.assert_golden(
      @core.Coupon::rate(coupon),
      expected_rate,
      atol=1.0e-12,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @core.CashFlow::amount(coupon),
      expected_amount,
      atol=1.0e-8,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testAccruedAmountInThePast" {
  with_overnight_coupon_vars(vars => {
    let coupon = vars.make_coupon(
      @time.Date::new(2021, 10, 18),
      @time.Date::new(2022, 1, 18),
    )
    let expected_amount = 10000.0 * 0.000987136104 * 31.0 / 360.0
    @testkit.assert_golden(
      @core.Coupon::accrued_amount(coupon, @time.Date::new(2021, 11, 18)),
      expected_amount,
      atol=1.0e-8,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testAccruedAmountSpanningToday" {
  with_overnight_coupon_vars(vars => {
    vars.link_flat_curve(0.0010)
    let coupon = vars.make_coupon(
      @time.Date::new(2021, 11, 10),
      @time.Date::new(2022, 1, 10),
    )
    let accrual_date = @time.Date::new(2021, 12, 10)
    let expected_amount = 10000.0 * 0.000926701551 * 30.0 / 360.0
    @testkit.assert_golden(
      @core.Coupon::accrued_amount(coupon, accrual_date),
      expected_amount,
      atol=1.0e-8,
      rtol=0.0,
    )

    @curvebase.Index::add_fixing(
      vars.sofr,
      @time.Date::new(2021, 11, 23),
      0.0007,
    )
    let expected_amount = 10000.0 * 0.000916700760 * 30.0 / 360.0
    @testkit.assert_golden(
      @core.Coupon::accrued_amount(coupon, accrual_date),
      expected_amount,
      atol=1.0e-8,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testAccruedAmountInTheFuture" {
  with_overnight_coupon_vars(vars => {
    vars.link_flat_curve(0.0010)
    let coupon = vars.make_coupon(
      @time.Date::new(2021, 12, 10),
      @time.Date::new(2022, 3, 10),
    )
    let expected_rate = 0.001000043057
    let expected_amount = 10000.0 * expected_rate * 31.0 / 360.0
    @testkit.assert_golden(
      @core.Coupon::accrued_amount(coupon, @time.Date::new(2022, 1, 10)),
      expected_amount,
      atol=1.0e-8,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testAccruedAmountOnPastHoliday" {
  with_overnight_coupon_vars(vars => {
    let coupon = vars.make_coupon(
      @time.Date::new(2021, 10, 18),
      @time.Date::new(2022, 1, 18),
    )
    @testkit.assert_golden(
      @core.Coupon::accrued_amount(coupon, @time.Date::new(2021, 11, 13)),
      10000.0 * 0.000074724810,
      atol=1.0e-8,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testAccruedAmountOnFutureHoliday" {
  with_overnight_coupon_vars(vars => {
    vars.link_flat_curve(0.0010)
    let coupon = vars.make_coupon(
      @time.Date::new(2021, 12, 10),
      @time.Date::new(2022, 3, 10),
    )
    @testkit.assert_golden(
      @core.Coupon::accrued_amount(coupon, @time.Date::new(2022, 1, 15)),
      10000.0 * 0.000100005012,
      atol=1.0e-8,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testIncorrectNumberOfLockoutDays" {
  with_overnight_coupon_vars(vars => {
    let start = @time.Date::new(2019, 7, 1)
    let end = @time.Date::new(2019, 7, 31)
    let number_of_fixings = vars.make_coupon(start, end).fixingDates().length()
    assert_overnight_coupon_error(() => {
      vars.make_coupon(start, end, lockout_days=number_of_fixings)
    })
    assert_overnight_coupon_error(() => {
      vars.make_coupon(start, end, lockout_days=-1)
    })
  })
}

///|
test "overnightindexedcoupon.cpp::testFutureCouponRateWithLookback" {
  with_overnight_coupon_vars(today=@time.Date::new(2019, 3, 12), vars => {
    vars.link_flat_curve(0.0250)
    let start = @time.Date::new(2019, 7, 1)
    let coupon_8_july = vars.make_coupon(
      start,
      @time.Date::new(2019, 7, 8),
      lookback_days=5,
    )
    @testkit.assert_golden(
      @core.Coupon::rate(coupon_8_july),
      0.0250050849311315,
      atol=1.0e-12,
      rtol=0.0,
    )
    let coupon_15_july = vars.make_coupon(
      start,
      @time.Date::new(2019, 7, 15),
      lookback_days=5,
    )
    @testkit.assert_golden(
      @core.Coupon::rate(coupon_15_july),
      0.0250118464503275,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testFutureCouponRateWithLookbackAndObservationShift" {
  with_overnight_coupon_vars(today=@time.Date::new(2019, 3, 12), vars => {
    vars.link_flat_curve(0.0250)
    let coupon = vars.make_coupon(
      @time.Date::new(2019, 7, 1),
      @time.Date::new(2019, 7, 8),
      lookback_days=5,
      apply_observation_shift=true,
    )
    @testkit.assert_golden(
      @core.Coupon::rate(coupon),
      0.025003472543756455,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testFutureCouponRateWithLookout" {
  with_overnight_coupon_vars(today=@time.Date::new(2019, 3, 12), vars => {
    vars.link_flat_curve(0.0250)
    let start = @time.Date::new(2019, 7, 1)
    let end = @time.Date::new(2019, 7, 15)
    let coupon = vars.make_coupon(start, end, lockout_days=2)
    let lockout_fixing = @curvebase.Index::fixing(
      vars.sofr,
      @time.Date::new(2019, 7, 10),
    )
    let curve = vars.forecast_curve.get()
    let expected_rate = (
        curve.discount(start) /
        curve.discount(@time.Date::new(2019, 7, 11)) *
        (1.0 + 1.0 / 360.0 * lockout_fixing) *
        (1.0 + 3.0 / 360.0 * lockout_fixing) -
        1.0
      ) *
      360.0 /
      14.0
    @testkit.assert_golden(
      @core.Coupon::rate(coupon),
      expected_rate,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testErrorWhenTelescopicValueDatesEnforcedWithLookback" {
  with_overnight_coupon_vars(vars => {
    let start = @time.Date::new(2019, 7, 1)
    let end = @time.Date::new(2019, 7, 31)
    assert_overnight_coupon_error(() => {
      vars.make_coupon(start, end, lookback_days=2, telescopic_value_dates=true)
    })
  })
}

///|
test "overnightindexedcoupon.cpp::testErrorWhenLookbackOrLockoutAppliedForSimpleAveraging" {
  with_overnight_coupon_vars(vars => {
    let start = @time.Date::new(2019, 7, 1)
    let end = @time.Date::new(2019, 7, 31)
    assert_overnight_coupon_error(() => {
      vars.make_coupon(
        start,
        end,
        lookback_days=2,
        averaging_method=@core.Simple,
      )
    })
    assert_overnight_coupon_error(() => {
      vars.make_coupon(
        start,
        end,
        lockout_days=2,
        averaging_method=@core.Simple,
      )
    })
    assert_overnight_coupon_error(() => {
      vars.make_coupon(
        start,
        end,
        apply_observation_shift=true,
        averaging_method=@core.Simple,
      )
    })
  })
}

///|
test "overnightindexedcoupon.cpp::testOvernightCouponAmountRounding" {
  with_overnight_coupon_vars(vars => {
    vars.link_flat_curve(0.0010)
    let start = @time.Date::new(2021, 12, 10)
    let end = @time.Date::new(2022, 1, 10)
    let unrounded = vars.make_coupon(start, end)
    let rounded = vars.make_coupon(start, end, rounding_precision=Some(5))
    let rounded_rate = @qlmath.closest_rounding(5).round(
      @core.Coupon::rate(unrounded),
    )
    let expected_amount = 10000.0 *
      rounded_rate *
      @core.Coupon::accrual_period(unrounded)
    let rounded_amount = @core.CashFlow::amount(rounded)
    assert_true(rounded_amount != @core.CashFlow::amount(unrounded))
    @testkit.assert_close_percent(rounded_amount, expected_amount, 1.0e-10)
  })
}

///|
test "overnightindexedcoupon.cpp::testInterestCalculatedAccrualDateFixingHoliday" {
  with_overnight_coupon_vars(today=@time.Date::new(2023, 4, 19), vars => {
    let fixing_calendar = @curvebase.Index::fixing_calendar(vars.sofr)
    vars.link_flat_curve(0.0432)
    let schedule = @schedules.MakeSchedule::new()
      .from(@time.Date::new(2021, 10, 15))
      .to(@time.Date::new(2023, 4, 14))
      .with_tenor(@time.Period::new(1, @time.Days))
      .with_calendar(fixing_calendar)
      .with_convention(vars.sofr.as_ibor_index().business_day_convention())
      .forwards()
      .build()
    let past_dates = schedule.dates()
    let past_rates = Array::make(past_dates.length(), 0.048)
    @curvebase.Index::clear_fixings(vars.sofr)
    @curvebase.Index::add_fixings_from_arrays(vars.sofr, past_dates, past_rates)
    let day_counter = @indexes.InterestRateIndex::day_counter(vars.sofr)
    let cases = [
      // Fixed coupon.
      (
        @time.Date::new(2021, 10, 15),
        @time.Date::new(2023, 4, 17),
        @time.Date::new(2022, 4, 15),
      ),
      // Forward coupon.
      (
        @time.Date::new(2024, 10, 18),
        @time.Date::new(2026, 4, 20),
        @time.Date::new(2025, 4, 18),
      ),
    ]
    let compound_factor = (rate, year_fraction) => 1.0 + rate * year_fraction
    let pay_date = date => fixing_calendar.advance(date, 2, @time.Days)
    for entry in cases {
      let (start, end, split_at) = entry
      assert_true(fixing_calendar.is_holiday(split_at))
      let total = vars.make_coupon(
        start,
        end,
        payment_date=pay_date(end),
        nominal=10000000.0,
      )
      let left = vars.make_coupon(
        start,
        split_at,
        payment_date=pay_date(split_at),
        nominal=10000000.0,
      )
      let right = vars.make_coupon(
        split_at,
        end,
        payment_date=@core.Coupon::date(total),
        nominal=10000000.0,
      )
      let compounded = compound_factor(
          @core.Coupon::rate(left),
          @core.Coupon::accrual_period(left),
        ) *
        compound_factor(
          @core.Coupon::rate(right),
          @core.Coupon::accrual_period(right),
        )
      let total_factor = compound_factor(
        @core.Coupon::rate(total),
        @core.Coupon::accrual_period(total),
      )
      let value_date = fixing_calendar.adjust(
        split_at,
        convention=@time.Preceding,
      )
      let maturity_date = fixing_calendar.adjust(
        split_at,
        convention=@time.Following,
      )
      let fixing = @curvebase.Index::fixing(vars.sofr, value_date)
      let adjustment = compound_factor(
          fixing,
          day_counter.year_fraction(value_date, maturity_date),
        ) /
        compound_factor(fixing, day_counter.year_fraction(value_date, split_at)) /
        compound_factor(
          fixing,
          day_counter.year_fraction(split_at, maturity_date),
        )
      @testkit.assert_golden(
        compounded * adjustment,
        total_factor,
        atol=1.0e-12,
        rtol=0.0,
      )
    }
  })
}

///|
test "overnightindexedcoupon.cpp::testErrorWhenCurveNullOrTooNarrow" {
  with_overnight_coupon_vars(today=@time.Date::new(2026, 3, 26), vars => {
    let coupon = vars.make_coupon(
      @time.Date::new(2026, 3, 31),
      @time.Date::new(2027, 3, 31),
      lookback_days=0,
      telescopic_value_dates=true,
      payment_date=@time.Date::new(2027, 4, 2),
      nominal=1.0,
    )
    assert_overnight_coupon_error(
      () => @core.Coupon::rate(coupon),
      message="null term structure set to this instance",
    )

    let get_curve = fn(
      end_date : @time.Date,
      extrapolate : Bool,
    ) -> &@yield.YieldTermStructure raise @base.QlError {
      let curve = @yield.DiscountCurve::new(
        [vars.today, end_date],
        [1.0, 0.9],
        @daycounters.Actual360::new().to_day_counter(),
      )
      if extrapolate {
        @curvebase.TermStructure::enable_extrapolation(curve)
      }
      curve
    }

    let accrual_end = @core.Coupon::accrual_end_date(coupon)
    vars.forecast_curve.link_to(Some(get_curve(accrual_end.sub_days(1), false)))
    assert_overnight_coupon_error(
      () => @core.Coupon::rate(coupon),
      message="coupon requires a range",
    )
    vars.forecast_curve.link_to(Some(get_curve(accrual_end, false)))
    ignore(@core.Coupon::rate(coupon))
    vars.forecast_curve.link_to(Some(get_curve(accrual_end.sub_days(1), true)))
    ignore(@core.Coupon::rate(coupon))
  })
}

///|
fn OvernightCouponTestVars::make_ex_coupon(
  self : OvernightCouponTestVars,
  ex_coupon_date : @time.Date,
) -> @coupons_swaps.OvernightIndexedCoupon raise @base.QlError {
  self.make_coupon(
    @time.Date::new(2026, 3, 31),
    @time.Date::new(2027, 3, 31),
    lookback_days=0,
    telescopic_value_dates=true,
    payment_date=@time.Date::new(2027, 4, 2),
    nominal=100.0,
    ex_coupon_date~,
  )
}

///|
test "overnightindexedcoupon.cpp::testExCouponAccruedAmountAroundAccrualEndDate" {
  with_overnight_coupon_vars(today=@time.Date::new(2026, 3, 26), vars => {
    vars.link_flat_curve(0.04)
    let ex_coupon_date = @time.Date::new(2027, 3, 27)
    let coupon = vars.make_ex_coupon(ex_coupon_date)
    assert_true(
      @core.CashFlow::trading_ex_coupon(coupon, ref_date=ex_coupon_date),
    )
    let accruals = [
      (ex_coupon_date, -0.0445, 1.0e-5),
      (@time.Date::new(2027, 3, 30), -0.01134, 1.0e-5),
      (@time.Date::new(2027, 3, 31), 0.0, 1.0e-12),
      (@time.Date::new(2027, 4, 1), 0.0, 1.0e-12),
    ]
    for entry in accruals {
      let (date, expected, tolerance) = entry
      @testkit.assert_golden(
        @core.Coupon::accrued_amount(coupon, date),
        expected,
        atol=tolerance,
        rtol=0.0,
      )
    }
  })
}

///|
test "overnightindexedcoupon.cpp::testAccruedAmountExCouponDateAfterAccrualEndDate" {
  with_overnight_coupon_vars(today=@time.Date::new(2026, 3, 26), vars => {
    vars.link_flat_curve(0.04)
    // The ex-coupon date is after the last interest date and before payment.
    let ex_coupon_date = @time.Date::new(2027, 4, 1)
    let coupon = vars.make_ex_coupon(ex_coupon_date)
    assert_true(
      @core.CashFlow::trading_ex_coupon(coupon, ref_date=ex_coupon_date),
    )
    @testkit.assert_golden(
      @core.Coupon::accrued_amount(coupon, ex_coupon_date),
      0.0,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testAccruedAmountInAdvance" {
  with_overnight_coupon_vars(today=@time.Date::new(2026, 4, 21), vars => {
    vars.link_flat_curve(0.04)
    let advance = vars.make_coupon(
      @time.Date::new(2027, 4, 23),
      @time.Date::new(2028, 4, 23),
      lookback_days=0,
      telescopic_value_dates=true,
      payment_date=@time.Date::new(2028, 4, 25),
      nominal=10000000.0,
      rate_computation_start_date=@time.Date::new(2026, 4, 23),
      rate_computation_end_date=@time.Date::new(2027, 4, 23),
    )
    let arrears = vars.make_coupon(
      advance.rateComputationStartDate(),
      advance.rateComputationEndDate(),
      lookback_days=0,
      telescopic_value_dates=true,
      nominal=10000000.0,
    )
    assert_eq(advance.interestDates(), arrears.interestDates())
    assert_eq(advance.valueDates(), arrears.valueDates())
    @testkit.assert_golden(
      @core.Coupon::rate(advance),
      @core.Coupon::rate(arrears),
      atol=1.0e-12,
      rtol=0.0,
    )

    let one_day_interest = @core.Coupon::rate(advance) /
      360.0 *
      @core.Coupon::nominal(advance)
    @testkit.assert_golden(
      @core.Coupon::accrued_amount(advance, vars.today),
      0.0,
      atol=1.0e-12,
      rtol=0.0,
    )
    for offset in 0..<4 {
      let date = @core.Coupon::accrual_start_date(advance).add_days(offset)
      @testkit.assert_golden(
        @core.Coupon::accrued_amount(advance, date),
        offset.to_double() * one_day_interest,
        atol=1.0e-12,
        rtol=0.0,
      )
    }
    let total_amount = @core.CashFlow::amount(advance)
    let accrual_end = @core.Coupon::accrual_end_date(advance)
    @testkit.assert_golden(
      @core.Coupon::accrued_amount(advance, accrual_end.sub_days(1)),
      total_amount - one_day_interest,
      atol=1.0e-12,
      rtol=0.0,
    )
    for offset in 0..<3 {
      @testkit.assert_golden(
        total_amount,
        @core.Coupon::accrued_amount(advance, accrual_end.add_days(offset)),
        atol=1.0e-12,
        rtol=0.0,
      )
    }
    @testkit.assert_golden(
      @core.Coupon::accrued_amount(
        advance,
        @core.Coupon::date(advance).add_days(1),
      ),
      0.0,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
priv struct OvernightHolidayAccrualTestCase {
  start_date : @time.Date
  end_date : @time.Date
  lookback_days : Int32
  observation_shift : Bool
  lockout_days : Int32
  day_counter : @time.DayCounter
  telescopic_lower_cut : @time.Date
  telescopic_upper_cut : @time.Date
  accruals : Array[(@time.Date, Double)]
}

///|
test "overnightindexedcoupon.cpp::testInterestCalculatedAccrualDateFixingHolidayAccruals" {
  with_overnight_coupon_vars(today=@time.Date::new(2025, 5, 29), vars => {
    vars.link_flat_curve(0.0433)
    @curvebase.Index::clear_fixings(vars.sofr)
    overnight_coupon_add_fixings(vars.sofr, [
      (2024, 10, 10, 0.0482),
      (2024, 10, 11, 0.0481),
      (2024, 10, 15, 0.0486),
      (2024, 10, 16, 0.0486),
      (2024, 10, 17, 0.0485),
      (2024, 10, 18, 0.0484),
      (2024, 10, 21, 0.0482),
      (2024, 10, 22, 0.0483),
      (2024, 10, 23, 0.0483),
      (2024, 10, 24, 0.0483),
      (2024, 10, 25, 0.0483),
      (2024, 10, 28, 0.0482),
      (2024, 10, 29, 0.0482),
      (2024, 10, 30, 0.0481),
      (2024, 10, 31, 0.049),
      (2024, 11, 1, 0.0486),
      (2024, 11, 4, 0.0482),
      (2024, 11, 5, 0.0482),
      (2024, 11, 6, 0.0481),
      (2024, 11, 7, 0.0482),
      (2024, 11, 8, 0.046),
      (2024, 11, 12, 0.046),
      (2024, 11, 13, 0.0459),
      (2024, 11, 14, 0.0458),
      (2024, 11, 15, 0.0457),
      (2024, 11, 18, 0.0457),
      (2024, 11, 19, 0.0457),
      (2024, 11, 20, 0.0456),
      (2024, 11, 21, 0.0457),
      (2024, 11, 22, 0.0457),
      (2024, 11, 25, 0.0458),
      (2024, 11, 26, 0.0458),
      (2024, 11, 27, 0.0457),
      (2024, 11, 29, 0.0459),
      (2024, 12, 2, 0.0464),
      (2024, 12, 3, 0.0464),
      (2024, 12, 4, 0.0459),
      (2024, 12, 5, 0.0459),
      (2024, 12, 6, 0.046),
      (2024, 12, 9, 0.0463),
      (2024, 12, 10, 0.0464),
      (2024, 12, 11, 0.0462),
      (2024, 12, 12, 0.0462),
      (2024, 12, 13, 0.046),
      (2024, 12, 16, 0.0465),
      (2024, 12, 17, 0.0462),
      (2024, 12, 18, 0.0457),
      (2024, 12, 19, 0.043),
      (2024, 12, 20, 0.043),
      (2024, 12, 23, 0.0431),
      (2024, 12, 24, 0.044),
      (2024, 12, 26, 0.0453),
      (2024, 12, 27, 0.0446),
      (2024, 12, 30, 0.0437),
      (2024, 12, 31, 0.0449),
      (2025, 1, 2, 0.044),
      (2025, 1, 3, 0.0431),
      (2025, 1, 6, 0.0427),
      (2025, 1, 7, 0.0427),
      (2025, 1, 8, 0.0429),
      (2025, 1, 9, 0.043),
      (2025, 1, 10, 0.043),
      (2025, 1, 13, 0.0429),
      (2025, 1, 14, 0.0428),
      (2025, 1, 15, 0.0428),
      (2025, 1, 16, 0.0429),
      (2025, 1, 17, 0.0429),
      (2025, 1, 21, 0.0429),
      (2025, 1, 22, 0.043),
      (2025, 1, 23, 0.0435),
      (2025, 1, 24, 0.0434),
      (2025, 1, 27, 0.0434),
      (2025, 1, 28, 0.0435),
      (2025, 1, 29, 0.0435),
      (2025, 1, 30, 0.0436),
      (2025, 1, 31, 0.0438),
      (2025, 2, 3, 0.0435),
      (2025, 2, 4, 0.0433),
      (2025, 2, 5, 0.0433),
      (2025, 2, 6, 0.0436),
      (2025, 2, 7, 0.0435),
      (2025, 2, 10, 0.0435),
      (2025, 2, 11, 0.0434),
      (2025, 2, 12, 0.0432),
      (2025, 2, 13, 0.0433),
      (2025, 2, 14, 0.0433),
      (2025, 2, 18, 0.0437),
      (2025, 2, 19, 0.0435),
      (2025, 2, 20, 0.0433),
      (2025, 2, 21, 0.0434),
      (2025, 2, 24, 0.0434),
      (2025, 2, 25, 0.0433),
      (2025, 2, 26, 0.0433),
      (2025, 2, 27, 0.0436),
      (2025, 2, 28, 0.0439),
      (2025, 3, 3, 0.0433),
      (2025, 3, 4, 0.0433),
      (2025, 3, 5, 0.0434),
      (2025, 3, 6, 0.0435),
      (2025, 3, 7, 0.0434),
      (2025, 3, 10, 0.0433),
      (2025, 3, 11, 0.0432),
      (2025, 3, 12, 0.0431),
      (2025, 3, 13, 0.043),
      (2025, 3, 14, 0.043),
      (2025, 3, 17, 0.0432),
      (2025, 3, 18, 0.0431),
      (2025, 3, 19, 0.0429),
      (2025, 3, 20, 0.0429),
      (2025, 3, 21, 0.043),
      (2025, 3, 24, 0.0431),
      (2025, 3, 25, 0.0433),
      (2025, 3, 26, 0.0435),
      (2025, 3, 27, 0.0436),
      (2025, 3, 28, 0.0434),
      (2025, 3, 31, 0.0441),
      (2025, 4, 1, 0.0439),
      (2025, 4, 2, 0.0437),
      (2025, 4, 3, 0.0439),
      (2025, 4, 4, 0.0435),
      (2025, 4, 7, 0.0433),
      (2025, 4, 8, 0.044),
      (2025, 4, 9, 0.0442),
      (2025, 4, 10, 0.0437),
      (2025, 4, 11, 0.0433),
      (2025, 4, 14, 0.0433),
      (2025, 4, 15, 0.0436),
      (2025, 4, 16, 0.0431),
      (2025, 4, 17, 0.0432),
      (2025, 4, 21, 0.0432),
      (2025, 4, 22, 0.043),
      (2025, 4, 23, 0.0428),
      (2025, 4, 24, 0.0429),
      (2025, 4, 25, 0.0433),
      (2025, 4, 28, 0.0436),
      (2025, 4, 29, 0.0436),
      (2025, 4, 30, 0.0441),
      (2025, 5, 1, 0.0439),
      (2025, 5, 2, 0.0436),
      (2025, 5, 5, 0.0433),
      (2025, 5, 6, 0.0432),
      (2025, 5, 7, 0.043),
      (2025, 5, 8, 0.0429),
      (2025, 5, 9, 0.0428),
      (2025, 5, 12, 0.0428),
      (2025, 5, 13, 0.043),
      (2025, 5, 14, 0.0429),
      (2025, 5, 15, 0.0431),
      (2025, 5, 16, 0.043),
      (2025, 5, 19, 0.0429),
      (2025, 5, 20, 0.0427),
      (2025, 5, 21, 0.0426),
      (2025, 5, 22, 0.0426),
      (2025, 5, 23, 0.0426),
      (2025, 5, 27, 0.0431),
      (2025, 5, 28, 0.0433),
      (2025, 5, 29, 0.0433),
    ])
    let fed_calendar = @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(market=@calendars.FederalReserve),
      ),
    )
    let cases : Array[OvernightHolidayAccrualTestCase] = [
      // coupon ends on a fixing holiday, vanilla case
      {
        start_date: @time.Date::new(2024, 10, 18),
        end_date: @time.Date::new(2025, 4, 18),
        lookback_days: 0,
        observation_shift: false,
        lockout_days: 0,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @base.null(),
        telescopic_upper_cut: @base.null(),
        accruals: [
          (@time.Date::new(2024, 10, 18), 0.0),
          (@time.Date::new(2024, 10, 19), 1344.444444444),
          (@time.Date::new(2024, 10, 20), 2688.88888888),
          (@time.Date::new(2024, 10, 21), 4033.333333333),
          (@time.Date::new(2024, 10, 22), 5372.76224074),
          (@time.Date::new(2025, 3, 2), 169984.93805796764),
          (@time.Date::new(2025, 3, 3), 171224.80883054345),
          (@time.Date::new(2025, 4, 17), 226499.35892772756),
          (@time.Date::new(2025, 4, 18), 227726.5388507987),
          (@time.Date::new(2025, 4, 19), 227726.5388507987),
          (@time.Date::new(2025, 4, 20), 227726.5388507987),
          (@time.Date::new(2025, 4, 21), 227726.5388507987),
          (@time.Date::new(2025, 4, 22), 227726.5388507987),
          (@time.Date::new(2025, 4, 23), 0.0),
        ],
      },
      // coupon ends on a fixing holiday with obs-shift, but no lookback
      {
        start_date: @time.Date::new(2024, 10, 18),
        end_date: @time.Date::new(2025, 4, 18),
        lookback_days: 0,
        observation_shift: true,
        lockout_days: 0,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @base.null(),
        telescopic_upper_cut: @base.null(),
        accruals: [
          (@time.Date::new(2024, 10, 18), 0.0),
          (@time.Date::new(2024, 10, 19), 1344.444444444),
          (@time.Date::new(2024, 10, 20), 2688.88888888),
          (@time.Date::new(2024, 10, 21), 4033.333333333),
          (@time.Date::new(2024, 10, 22), 5372.76224074),
          (@time.Date::new(2025, 3, 2), 169984.93805796764),
          (@time.Date::new(2025, 3, 3), 171224.80883054345),
          (@time.Date::new(2025, 4, 17), 226499.35892772756),
          (@time.Date::new(2025, 4, 18), 227726.5388507987),
          (@time.Date::new(2025, 4, 19), 227726.5388507987),
          (@time.Date::new(2025, 4, 20), 227726.5388507987),
          (@time.Date::new(2025, 4, 21), 227726.5388507987),
          (@time.Date::new(2025, 4, 22), 227726.5388507987),
          (@time.Date::new(2025, 4, 23), 0.0),
        ],
      },
      // coupon ends on a fixing holiday with 4d lockout
      {
        start_date: @time.Date::new(2024, 10, 18),
        end_date: @time.Date::new(2025, 4, 18),
        lookback_days: 0,
        observation_shift: false,
        lockout_days: 4,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @base.null(),
        telescopic_upper_cut: @base.null(),
        accruals: [
          (@time.Date::new(2024, 10, 18), 0.0),
          (@time.Date::new(2024, 10, 19), 1344.444444444),
          (@time.Date::new(2024, 10, 20), 2688.88888888),
          (@time.Date::new(2024, 10, 21), 4033.333333333),
          (@time.Date::new(2024, 10, 22), 5372.76224074),
          (@time.Date::new(2025, 3, 2), 169984.93805796764),
          (@time.Date::new(2025, 3, 3), 171224.80883054345),
          (@time.Date::new(2025, 4, 17), 226496.51858061668),
          (@time.Date::new(2025, 4, 18), 227726.53885632323),
          (@time.Date::new(2025, 4, 19), 227726.53885632323),
          (@time.Date::new(2025, 4, 20), 227726.53885632323),
          (@time.Date::new(2025, 4, 21), 227726.53885632323),
          (@time.Date::new(2025, 4, 22), 227726.53885632323),
          (@time.Date::new(2025, 4, 23), 0.0),
        ],
      },
      // coupon ends on a fixing holiday with 4d lockout, with obs-shift but no lookback
      {
        start_date: @time.Date::new(2024, 10, 18),
        end_date: @time.Date::new(2025, 4, 18),
        lookback_days: 0,
        observation_shift: true,
        lockout_days: 4,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @base.null(),
        telescopic_upper_cut: @base.null(),
        accruals: [
          (@time.Date::new(2024, 10, 18), 0.0),
          (@time.Date::new(2024, 10, 19), 1344.444444444),
          (@time.Date::new(2024, 10, 20), 2688.88888888),
          (@time.Date::new(2024, 10, 21), 4033.333333333),
          (@time.Date::new(2024, 10, 22), 5372.76224074),
          (@time.Date::new(2025, 3, 2), 169984.93805796764),
          (@time.Date::new(2025, 3, 3), 171224.80883054345),
          (@time.Date::new(2025, 4, 17), 226496.51858061668),
          (@time.Date::new(2025, 4, 18), 227726.53885632323),
          (@time.Date::new(2025, 4, 19), 227726.53885632323),
          (@time.Date::new(2025, 4, 20), 227726.53885632323),
          (@time.Date::new(2025, 4, 21), 227726.53885632323),
          (@time.Date::new(2025, 4, 22), 227726.53885632323),
          (@time.Date::new(2025, 4, 23), 0.0),
        ],
      },
      // coupon ends on a fixing holiday with 5d lookback
      {
        start_date: @time.Date::new(2024, 10, 18),
        end_date: @time.Date::new(2025, 4, 18),
        lookback_days: 5,
        observation_shift: false,
        lockout_days: 0,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @base.null(),
        telescopic_upper_cut: @base.null(),
        accruals: [
          (@time.Date::new(2024, 10, 18), 0.0),
          (@time.Date::new(2024, 10, 19), 1338.888888888),
          (@time.Date::new(2024, 10, 20), 2677.777777777),
          (@time.Date::new(2024, 10, 21), 4016.666666666),
          (@time.Date::new(2024, 10, 22), 5353.314449075),
          (@time.Date::new(2025, 3, 2), 171188.0732570225),
          (@time.Date::new(2025, 3, 3), 172413.9709083072),
          (@time.Date::new(2025, 4, 17), 227743.262731344),
          (@time.Date::new(2025, 4, 18), 228984.79712184728),
          (@time.Date::new(2025, 4, 19), 228984.79712184728),
          (@time.Date::new(2025, 4, 20), 228984.79712184728),
          (@time.Date::new(2025, 4, 21), 228984.79712184728),
          (@time.Date::new(2025, 4, 22), 228984.79712184728),
          (@time.Date::new(2025, 4, 23), 0.0),
        ],
      },
      // coupon ends on a fixing holiday with 5d lookback and obs-shift
      {
        start_date: @time.Date::new(2024, 10, 18),
        end_date: @time.Date::new(2025, 4, 18),
        lookback_days: 5,
        observation_shift: true,
        lockout_days: 0,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @base.null(),
        telescopic_upper_cut: @base.null(),
        accruals: [
          (@time.Date::new(2024, 10, 18), 0.0),
          (@time.Date::new(2024, 10, 19), 1338.888888888),
          (@time.Date::new(2024, 10, 20), 2677.777777777),
          (@time.Date::new(2024, 10, 21), 4016.666666666),
          (@time.Date::new(2024, 10, 22), 5347.239116048),
          (@time.Date::new(2025, 3, 1), 169713.19769125758),
          (@time.Date::new(2025, 3, 2), 170979.7140919386),
          (@time.Date::new(2025, 3, 3), 172246.23049261962),
          (@time.Date::new(2025, 4, 17), 227590.6084479198),
          (@time.Date::new(2025, 4, 18), 228832.36294407956),
          (@time.Date::new(2025, 4, 19), 228832.36294407956),
          (@time.Date::new(2025, 4, 20), 228832.36294407956),
          (@time.Date::new(2025, 4, 21), 228832.36294407956),
          (@time.Date::new(2025, 4, 22), 228832.36294407956),
          (@time.Date::new(2025, 4, 23), 0.0),
        ],
      },
      // coupon ends on a fixing holiday with 5d lookback and 4d lockout
      {
        start_date: @time.Date::new(2024, 10, 18),
        end_date: @time.Date::new(2025, 4, 18),
        lookback_days: 5,
        observation_shift: false,
        lockout_days: 4,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @base.null(),
        telescopic_upper_cut: @base.null(),
        accruals: [
          (@time.Date::new(2024, 10, 18), 0.0),
          (@time.Date::new(2024, 10, 19), 1338.8888888887784),
          (@time.Date::new(2024, 10, 20), 2677.7777777775568),
          (@time.Date::new(2024, 10, 21), 4016.666666666),
          (@time.Date::new(2024, 10, 22), 5353.314449074),
          (@time.Date::new(2025, 3, 2), 171188.07325702257),
          (@time.Date::new(2025, 3, 3), 172413.970908307),
          (@time.Date::new(2025, 4, 17), 227714.85583612081),
          (@time.Date::new(2025, 4, 18), 228950.70471453448),
          (@time.Date::new(2025, 4, 19), 228950.70471453448),
          (@time.Date::new(2025, 4, 20), 228950.70471453448),
          (@time.Date::new(2025, 4, 21), 228950.70471453448),
          (@time.Date::new(2025, 4, 22), 228950.70471453448),
          (@time.Date::new(2025, 4, 23), 0.0),
        ],
      },
      // coupon ends on a fixing holiday with 5d lookback, obs-shift, and 4d lockout
      {
        start_date: @time.Date::new(2024, 10, 18),
        end_date: @time.Date::new(2025, 4, 18),
        lookback_days: 5,
        observation_shift: true,
        lockout_days: 4,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @base.null(),
        telescopic_upper_cut: @base.null(),
        accruals: [
          (@time.Date::new(2024, 10, 18), 0.0),
          (@time.Date::new(2024, 10, 19), 1338.8888888887784),
          (@time.Date::new(2024, 10, 20), 2677.7777777775568),
          (@time.Date::new(2024, 10, 21), 4016.666666666),
          (@time.Date::new(2024, 10, 22), 5347.2391160482857),
          (@time.Date::new(2025, 3, 1), 169713.19769125758),
          (@time.Date::new(2025, 3, 2), 170979.7140919386),
          (@time.Date::new(2025, 3, 3), 172246.23049261962),
          (@time.Date::new(2025, 4, 17), 227562.35458301706),
          (@time.Date::new(2025, 4, 18), 228798.4531716943),
          (@time.Date::new(2025, 4, 19), 228798.4531716943),
          (@time.Date::new(2025, 4, 20), 228798.4531716943),
          (@time.Date::new(2025, 4, 21), 228798.4531716943),
          (@time.Date::new(2025, 4, 22), 228798.4531716943),
          (@time.Date::new(2025, 4, 23), 0.0),
        ],
      },
      // coupon starts on a fixing holiday
      {
        start_date: @time.Date::new(2025, 4, 18),
        end_date: @time.Date::new(2025, 5, 19),
        lookback_days: 0,
        observation_shift: false,
        lockout_days: 0,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @base.null(),
        telescopic_upper_cut: @base.null(),
        accruals: [
          (@time.Date::new(2025, 4, 18), 0.0),
          (@time.Date::new(2025, 4, 19), 1200.0),
          (@time.Date::new(2025, 4, 20), 2400.0),
          (@time.Date::new(2025, 4, 21), 3600.0),
          (@time.Date::new(2025, 4, 22), 4800.432),
          (@time.Date::new(2025, 5, 15), 32462.79161128074),
          (@time.Date::new(2025, 5, 16), 33663.900351055265),
          (@time.Date::new(2025, 5, 17), 34862.365761374473),
          (@time.Date::new(2025, 5, 18), 36060.831171695892),
          (@time.Date::new(2025, 5, 19), 37259.296582012881),
          (@time.Date::new(2025, 5, 20), 37259.296582012881),
          (@time.Date::new(2025, 5, 21), 37259.296582012881),
          (@time.Date::new(2025, 5, 22), 0.0),
        ],
      },
      // test daycounter different than index with lookback
      {
        start_date: @time.Date::new(2025, 4, 18),
        end_date: @time.Date::new(2025, 5, 19),
        lookback_days: 5,
        observation_shift: true,
        lockout_days: 0,
        day_counter: @daycounters.Actual365Fixed::new().to_day_counter(),
        telescopic_lower_cut: @base.null(),
        telescopic_upper_cut: @base.null(),
        accruals: [
          (@time.Date::new(2025, 4, 18), 0.0),
          (@time.Date::new(2025, 4, 19), 1197.2602739727813),
          (@time.Date::new(2025, 4, 20), 2394.5205479455626),
          (@time.Date::new(2025, 4, 21), 3591.780821918343),
          (@time.Date::new(2025, 4, 22), 4756.5963949772768),
          (@time.Date::new(2025, 5, 15), 32114.584259337709),
          (@time.Date::new(2025, 5, 16), 33294.244344813727),
          (@time.Date::new(2025, 5, 17), 34449.672542982727),
          (@time.Date::new(2025, 5, 18), 35637.592285844192),
          (@time.Date::new(2025, 5, 19), 36825.512028705671),
          (@time.Date::new(2025, 5, 20), 36825.512028705671),
          (@time.Date::new(2025, 5, 21), 36825.512028705671),
          (@time.Date::new(2025, 5, 22), 0.0),
        ],
      },
      // test daycounter different than index
      {
        start_date: @time.Date::new(2025, 4, 18),
        end_date: @time.Date::new(2025, 5, 19),
        lookback_days: 0,
        observation_shift: false,
        lockout_days: 0,
        day_counter: @daycounters.Actual365Fixed::new().to_day_counter(),
        telescopic_lower_cut: @base.null(),
        telescopic_upper_cut: @base.null(),
        accruals: [
          (@time.Date::new(2025, 4, 18), 0.0),
          (@time.Date::new(2025, 4, 19), 1183.5616438346101),
          (@time.Date::new(2025, 4, 20), 2367.1232876714103),
          (@time.Date::new(2025, 4, 21), 3550.6849315060199),
          (@time.Date::new(2025, 4, 22), 4734.6726575326247),
          (@time.Date::new(2025, 5, 15), 32018.095835783744),
          (@time.Date::new(2025, 5, 16), 33202.751031177795),
          (@time.Date::new(2025, 5, 17), 34384.799107109066),
          (@time.Date::new(2025, 5, 18), 35566.847183042526),
          (@time.Date::new(2025, 5, 19), 36748.895258971606),
          (@time.Date::new(2025, 5, 20), 36748.895258971606),
          (@time.Date::new(2025, 5, 21), 36748.895258971606),
          (@time.Date::new(2025, 5, 22), 0.0),
        ],
      },
      // lookback lands on a fixing holiday without obs-shift
      {
        start_date: @time.Date::new(2025, 4, 25),
        end_date: @time.Date::new(2025, 5, 27),
        lookback_days: 5,
        observation_shift: false,
        lockout_days: 0,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @base.null(),
        telescopic_upper_cut: @base.null(),
        accruals: [
          (@time.Date::new(2025, 4, 25), 0.0),
          (@time.Date::new(2025, 4, 26), 1200.0),
          (@time.Date::new(2025, 4, 27), 2400.0),
          (@time.Date::new(2025, 4, 28), 3600.0),
          (@time.Date::new(2025, 5, 22), 32462.79161128074),
          (@time.Date::new(2025, 5, 23), 33663.900351055265),
          (@time.Date::new(2025, 5, 24), 34862.365761374473),
          (@time.Date::new(2025, 5, 25), 36060.831171695892),
          (@time.Date::new(2025, 5, 26), 37259.296582012881),
          (@time.Date::new(2025, 5, 27), 38457.761992334308),
          (@time.Date::new(2025, 5, 28), 38457.761992334308),
          (@time.Date::new(2025, 5, 29), 38457.761992334308),
          (@time.Date::new(2025, 5, 30), 0.0),
        ],
      },
      // lookback lands on a fixing holiday with obs-shift
      {
        start_date: @time.Date::new(2025, 4, 25),
        end_date: @time.Date::new(2025, 5, 27),
        lookback_days: 5,
        observation_shift: true,
        lockout_days: 0,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @base.null(),
        telescopic_upper_cut: @base.null(),
        accruals: [
          (@time.Date::new(2025, 4, 25), 0.0),
          (@time.Date::new(2025, 4, 26), 1200.0),
          (@time.Date::new(2025, 4, 27), 2400.0),
          (@time.Date::new(2025, 4, 28), 3600.0),
          (@time.Date::new(2025, 5, 22), 32463.887689144285),
          (@time.Date::new(2025, 5, 23), 33665.178902847132),
          (@time.Date::new(2025, 5, 24), 34857.396658668215),
          (@time.Date::new(2025, 5, 25), 36059.3758537947),
          (@time.Date::new(2025, 5, 26), 37261.355048921192),
          (@time.Date::new(2025, 5, 27), 38463.334244047684),
          (@time.Date::new(2025, 5, 28), 38463.334244047684),
          (@time.Date::new(2025, 5, 29), 38463.334244047684),
          (@time.Date::new(2025, 5, 30), 0.0),
        ],
      },
      // Coupon period spans fixing holiday
      {
        start_date: @time.Date::new(2025, 4, 14),
        end_date: @time.Date::new(2025, 5, 14),
        lookback_days: 0,
        observation_shift: false,
        lockout_days: 0,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @base.null(),
        telescopic_upper_cut: @base.null(),
        accruals: [
          (@time.Date::new(2025, 4, 14), 0.0),
          (@time.Date::new(2025, 4, 15), 1202.7777777778858),
          (@time.Date::new(2025, 4, 16), 2414.0345586420867),
          (@time.Date::new(2025, 4, 17), 3611.5457944463355),
          (@time.Date::new(2025, 4, 18), 4811.9791799416953),
          (@time.Date::new(2025, 4, 19), 6012.4125654370528),
          (@time.Date::new(2025, 5, 10), 31317.54145558663),
          (@time.Date::new(2025, 5, 11), 32510.011880697577),
          (@time.Date::new(2025, 5, 12), 33702.482305808524),
          (@time.Date::new(2025, 5, 13), 34895.378045369798),
          (@time.Date::new(2025, 5, 14), 36093.990548857757),
          (@time.Date::new(2025, 5, 15), 36093.990548857757),
          (@time.Date::new(2025, 5, 16), 36093.990548857757),
          (@time.Date::new(2025, 5, 17), 0.0),
        ],
      },
      // Partially fixed coupon
      {
        start_date: @time.Date::new(2025, 4, 14),
        end_date: @time.Date::new(2025, 6, 16),
        lookback_days: 0,
        observation_shift: false,
        lockout_days: 0,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @time.Date::new(2025, 6, 11),
        telescopic_upper_cut: @time.Date::new(2025, 6, 14),
        accruals: [
          (@time.Date::new(2025, 4, 14), 0.0),
          (@time.Date::new(2025, 4, 15), 1202.7777777778858),
          (@time.Date::new(2025, 4, 16), 2414.0345586420867),
          (@time.Date::new(2025, 4, 17), 3611.5457944463355),
          (@time.Date::new(2025, 4, 18), 4811.9791799416953),
          (@time.Date::new(2025, 4, 19), 6012.4125654370528),
          (@time.Date::new(2025, 5, 28), 52812.944149152048),
          (@time.Date::new(2025, 5, 29), 54022.074150490429),
          (@time.Date::new(2025, 5, 30), 55231.349583297902),
          (@time.Date::new(2025, 5, 31), 56440.988690997779),
          (@time.Date::new(2025, 6, 1), 57650.627798697671),
          (@time.Date::new(2025, 6, 2), 58860.266906397563),
          (@time.Date::new(2025, 6, 3), 60070.197028672112),
          (@time.Date::new(2025, 6, 4), 61280.272687407327),
          (@time.Date::new(2025, 6, 5), 62490.493900104753),
          (@time.Date::new(2025, 6, 6), 63700.860684274834),
          (@time.Date::new(2025, 6, 7), 64911.518669761303),
          (@time.Date::new(2025, 6, 8), 66122.176655245552),
          (@time.Date::new(2025, 6, 9), 67332.83464073202),
          (@time.Date::new(2025, 6, 10), 68543.783885914861),
          (@time.Date::new(2025, 6, 11), 69754.878790140312),
          (@time.Date::new(2025, 6, 12), 70966.119370929882),
          (@time.Date::new(2025, 6, 13), 72177.505645807381),
          (@time.Date::new(2025, 6, 14), 73389.183367278398),
          (@time.Date::new(2025, 6, 15), 74600.861088749429),
          (@time.Date::new(2025, 6, 16), 75812.538810220431),
          (@time.Date::new(2025, 6, 17), 75812.538810220431),
          (@time.Date::new(2025, 6, 18), 75812.538810220431),
          (@time.Date::new(2025, 6, 19), 0.0),
        ],
      },
      // Partially fixed coupon with 1d lockout
      {
        start_date: @time.Date::new(2025, 4, 14),
        end_date: @time.Date::new(2025, 6, 16),
        lookback_days: 0,
        observation_shift: false,
        lockout_days: 1,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @time.Date::new(2025, 6, 11),
        telescopic_upper_cut: @time.Date::new(2025, 6, 14),
        accruals: [
          (@time.Date::new(2025, 4, 14), 0.0),
          (@time.Date::new(2025, 4, 15), 1202.7777777778858),
          (@time.Date::new(2025, 4, 16), 2414.0345586420867),
          (@time.Date::new(2025, 4, 17), 3611.5457944463355),
          (@time.Date::new(2025, 4, 18), 4811.9791799416953),
          (@time.Date::new(2025, 4, 19), 6012.4125654370528),
          (@time.Date::new(2025, 5, 28), 52812.944149152048),
          (@time.Date::new(2025, 5, 29), 54022.074150490429),
          (@time.Date::new(2025, 5, 30), 55231.349583297902),
          (@time.Date::new(2025, 5, 31), 56440.988690997779),
          (@time.Date::new(2025, 6, 1), 57650.627798697671),
          (@time.Date::new(2025, 6, 2), 58860.266906397563),
          (@time.Date::new(2025, 6, 3), 60070.197028672112),
          (@time.Date::new(2025, 6, 4), 61280.272687407327),
          (@time.Date::new(2025, 6, 5), 62490.493900104753),
          (@time.Date::new(2025, 6, 6), 63700.860684274834),
          (@time.Date::new(2025, 6, 7), 64911.518669761303),
          (@time.Date::new(2025, 6, 8), 66122.176655245552),
          (@time.Date::new(2025, 6, 9), 67332.83464073202),
          (@time.Date::new(2025, 6, 10), 68543.783885914861),
          (@time.Date::new(2025, 6, 11), 69754.878790140312),
          (@time.Date::new(2025, 6, 12), 70966.119370929882),
          (@time.Date::new(2025, 6, 13), 72177.505645807381),
          (@time.Date::new(2025, 6, 14), 73389.037632296531),
          (@time.Date::new(2025, 6, 15), 74600.569618785696),
          (@time.Date::new(2025, 6, 16), 75812.101605274845),
          (@time.Date::new(2025, 6, 17), 75812.101605274845),
          (@time.Date::new(2025, 6, 18), 75812.101605274845),
          (@time.Date::new(2025, 6, 19), 0.0),
        ],
      },
      // Partially fixed coupon with 5d lockout
      {
        start_date: @time.Date::new(2025, 4, 14),
        end_date: @time.Date::new(2025, 6, 16),
        lookback_days: 0,
        observation_shift: false,
        lockout_days: 5,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @time.Date::new(2025, 6, 11),
        telescopic_upper_cut: @time.Date::new(2025, 6, 19),
        accruals: [
          (@time.Date::new(2025, 4, 14), 0.0),
          (@time.Date::new(2025, 4, 15), 1202.7777777778858),
          (@time.Date::new(2025, 4, 16), 2414.0345586420867),
          (@time.Date::new(2025, 4, 17), 3611.5457944463355),
          (@time.Date::new(2025, 4, 18), 4811.9791799416953),
          (@time.Date::new(2025, 4, 19), 6012.4125654370528),
          (@time.Date::new(2025, 5, 28), 52812.944149152048),
          (@time.Date::new(2025, 5, 29), 54022.074150490429),
          (@time.Date::new(2025, 5, 30), 55231.349583297902),
          (@time.Date::new(2025, 5, 31), 56440.988690997779),
          (@time.Date::new(2025, 6, 1), 57650.627798697671),
          (@time.Date::new(2025, 6, 2), 58860.266906397563),
          (@time.Date::new(2025, 6, 3), 60070.197028672112),
          (@time.Date::new(2025, 6, 4), 61280.272687407327),
          (@time.Date::new(2025, 6, 5), 62490.493900104753),
          (@time.Date::new(2025, 6, 6), 63700.860684274834),
          (@time.Date::new(2025, 6, 7), 64911.518669761303),
          (@time.Date::new(2025, 6, 8), 66122.176655245552),
          (@time.Date::new(2025, 6, 9), 67332.83464073202),
          (@time.Date::new(2025, 6, 10), 68543.929550799468),
          (@time.Date::new(2025, 6, 11), 69755.170154954802),
          (@time.Date::new(2025, 6, 12), 70966.556470726253),
          (@time.Date::new(2025, 6, 13), 72178.088515641997),
          (@time.Date::new(2025, 6, 14), 73389.766307232479),
          (@time.Date::new(2025, 6, 15), 74601.44409882075),
          (@time.Date::new(2025, 6, 16), 75813.121890411217),
          (@time.Date::new(2025, 6, 17), 75813.121890411217),
          (@time.Date::new(2025, 6, 18), 75813.121890411217),
          (@time.Date::new(2025, 6, 19), 0.0),
        ],
      },
      // partially fixed 5d lookback
      {
        start_date: @time.Date::new(2025, 4, 23),
        end_date: @time.Date::new(2025, 6, 23),
        lookback_days: 5,
        observation_shift: false,
        lockout_days: 0,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @base.null(),
        telescopic_upper_cut: @base.null(),
        accruals: [
          (@time.Date::new(2025, 4, 23), 0.0),
          (@time.Date::new(2025, 4, 24), 1211.111111110160),
          (@time.Date::new(2025, 4, 25), 2408.478330246930),
          (@time.Date::new(2025, 4, 26), 3608.767347644810),
          (@time.Date::new(2025, 4, 27), 4809.056365047140),
          (@time.Date::new(2025, 4, 28), 6009.345382445020),
          (@time.Date::new(2025, 5, 28), 42072.0404553032),
          (@time.Date::new(2025, 5, 29), 43263.1417778784),
          (@time.Date::new(2025, 5, 30), 44451.5945829904),
          (@time.Date::new(2025, 5, 31), 45640.1880216828),
          (@time.Date::new(2025, 6, 8), 55246.0306584401),
          (@time.Date::new(2025, 6, 9), 56455.3805639378),
          (@time.Date::new(2025, 6, 10), 57665.0214144325),
          (@time.Date::new(2025, 6, 11), 58874.8077665890),
          (@time.Date::new(2025, 6, 12), 60084.7396379112),
          (@time.Date::new(2025, 6, 13), 61294.8170459027),
          (@time.Date::new(2025, 6, 14), 62505.1855855885),
          (@time.Date::new(2025, 6, 15), 63715.5541252765),
          (@time.Date::new(2025, 6, 16), 64925.9226649645),
          (@time.Date::new(2025, 6, 17), 66136.5823947113),
          (@time.Date::new(2025, 6, 18), 67347.3877486774),
          (@time.Date::new(2025, 6, 19), 68558.3387443800),
          (@time.Date::new(2025, 6, 20), 69769.2897400826),
          (@time.Date::new(2025, 6, 21), 70980.5320542944),
          (@time.Date::new(2025, 6, 22), 72191.7743685063),
          (@time.Date::new(2025, 6, 23), 73403.0166827182),
          (@time.Date::new(2025, 6, 24), 73403.0166827182),
          (@time.Date::new(2025, 6, 25), 73403.0166827182),
          (@time.Date::new(2025, 6, 26), 0.0),
        ],
      },
      // partially fixed 5d lookback with obsshift
      {
        start_date: @time.Date::new(2025, 4, 23),
        end_date: @time.Date::new(2025, 6, 23),
        lookback_days: 5,
        observation_shift: true,
        lockout_days: 0,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @time.Date::new(2025, 6, 10),
        telescopic_upper_cut: @time.Date::new(2025, 6, 21),
        accruals: [
          (@time.Date::new(2025, 4, 23), 0.0),
          (@time.Date::new(2025, 4, 24), 1211.111111110160),
          (@time.Date::new(2025, 4, 25), 2408.478330246930),
          (@time.Date::new(2025, 4, 26), 3604.817199922560),
          (@time.Date::new(2025, 4, 27), 4806.422933230080),
          (@time.Date::new(2025, 4, 28), 6008.0286665376),
          (@time.Date::new(2025, 4, 29), 7208.999619405480),
          (@time.Date::new(2025, 5, 28), 42077.6147132629),
          (@time.Date::new(2025, 5, 29), 43268.7166970069),
          (@time.Date::new(2025, 5, 30), 44457.1701618179),
          (@time.Date::new(2025, 5, 31), 45645.7642602892),
          (@time.Date::new(2025, 6, 8), 55248.4485876401),
          (@time.Date::new(2025, 6, 9), 56449.5018178061),
          (@time.Date::new(2025, 6, 10), 57659.1082384094),
          (@time.Date::new(2025, 6, 11), 58868.8643952469),
          (@time.Date::new(2025, 6, 12), 60078.7700574061),
          (@time.Date::new(2025, 6, 13), 61288.8250130815),
          (@time.Date::new(2025, 6, 14), 62515.4436336153),
          (@time.Date::new(2025, 6, 15), 63717.6637034925),
          (@time.Date::new(2025, 6, 16), 64919.8837733697),
          (@time.Date::new(2025, 6, 17), 66130.5341082391),
          (@time.Date::new(2025, 6, 18), 67341.3329076791),
          (@time.Date::new(2025, 6, 19), 68552.2800428873),
          (@time.Date::new(2025, 6, 20), 69754.9516225870),
          (@time.Date::new(2025, 6, 21), 70966.1922121385),
          (@time.Date::new(2025, 6, 22), 72169.0090292934),
          (@time.Date::new(2025, 6, 23), 73371.8258464483),
          (@time.Date::new(2025, 6, 24), 73371.8258464483),
          (@time.Date::new(2025, 6, 25), 73371.8258464483),
          (@time.Date::new(2025, 6, 26), 0.0),
        ],
      },
      // partially fixed 5d lookback with 4d lockout
      {
        start_date: @time.Date::new(2025, 4, 23),
        end_date: @time.Date::new(2025, 6, 23),
        lookback_days: 5,
        observation_shift: false,
        lockout_days: 5,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @base.null(),
        telescopic_upper_cut: @base.null(),
        accruals: [
          (@time.Date::new(2025, 4, 23), 0.0),
          (@time.Date::new(2025, 4, 24), 1211.111111110160),
          (@time.Date::new(2025, 4, 25), 2408.478330246930),
          (@time.Date::new(2025, 4, 26), 3608.767347644810),
          (@time.Date::new(2025, 4, 27), 4809.056365047140),
          (@time.Date::new(2025, 4, 28), 6009.345382445020),
          (@time.Date::new(2025, 5, 28), 42072.0404553032),
          (@time.Date::new(2025, 5, 29), 43263.1417778784),
          (@time.Date::new(2025, 5, 30), 44451.5945829904),
          (@time.Date::new(2025, 5, 31), 45640.1880216828),
          (@time.Date::new(2025, 6, 8), 55246.0306584401),
          (@time.Date::new(2025, 6, 9), 56455.3805639378),
          (@time.Date::new(2025, 6, 10), 57665.0214144325),
          (@time.Date::new(2025, 6, 11), 58874.8077665890),
          (@time.Date::new(2025, 6, 12), 60084.7396379112),
          (@time.Date::new(2025, 6, 13), 61294.8170459027),
          (@time.Date::new(2025, 6, 14), 62505.0400080696),
          (@time.Date::new(2025, 6, 15), 63715.2629702364),
          (@time.Date::new(2025, 6, 16), 64925.4859324033),
          (@time.Date::new(2025, 6, 17), 66136.1456096188),
          (@time.Date::new(2025, 6, 18), 67346.9509110469),
          (@time.Date::new(2025, 6, 19), 68557.9018542048),
          (@time.Date::new(2025, 6, 20), 69768.8527973628),
          (@time.Date::new(2025, 6, 21), 70980.0950590167),
          (@time.Date::new(2025, 6, 22), 72191.3373206706),
          (@time.Date::new(2025, 6, 23), 73402.5795823268),
          (@time.Date::new(2025, 6, 24), 73402.5795823268),
          (@time.Date::new(2025, 6, 25), 73402.5795823268),
          (@time.Date::new(2025, 6, 26), 0.0),
        ],
      },
      // partially fixed 5d lookback with obsshift and 4d lockout
      {
        start_date: @time.Date::new(2025, 4, 23),
        end_date: @time.Date::new(2025, 6, 23),
        lookback_days: 5,
        observation_shift: true,
        lockout_days: 4,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @time.Date::new(2025, 6, 10),
        telescopic_upper_cut: @time.Date::new(2025, 6, 26),
        accruals: [
          (@time.Date::new(2025, 4, 23), 0.0),
          (@time.Date::new(2025, 4, 24), 1211.111111110160),
          (@time.Date::new(2025, 4, 25), 2408.478330246930),
          (@time.Date::new(2025, 4, 26), 3604.817199922560),
          (@time.Date::new(2025, 4, 27), 4806.422933230080),
          (@time.Date::new(2025, 4, 28), 6008.0286665376),
          (@time.Date::new(2025, 4, 29), 7208.999619405480),
          (@time.Date::new(2025, 5, 28), 42077.6147132629),
          (@time.Date::new(2025, 5, 29), 43268.7166970069),
          (@time.Date::new(2025, 5, 30), 44457.1701618179),
          (@time.Date::new(2025, 5, 31), 45645.7642602892),
          (@time.Date::new(2025, 6, 8), 55248.4485876401),
          (@time.Date::new(2025, 6, 9), 56449.5018178061),
          (@time.Date::new(2025, 6, 10), 57659.1082384094),
          (@time.Date::new(2025, 6, 11), 58868.8643952469),
          (@time.Date::new(2025, 6, 12), 60078.7700574061),
          (@time.Date::new(2025, 6, 13), 61288.8250130815),
          (@time.Date::new(2025, 6, 14), 62515.4436336153),
          (@time.Date::new(2025, 6, 15), 63717.6637034925),
          (@time.Date::new(2025, 6, 16), 64919.8837733697),
          (@time.Date::new(2025, 6, 17), 66130.6771547586),
          (@time.Date::new(2025, 6, 18), 67341.6191264041),
          (@time.Date::new(2025, 6, 19), 68552.7095548175),
          (@time.Date::new(2025, 6, 20), 69755.3886698143),
          (@time.Date::new(2025, 6, 21), 70966.7750118714),
          (@time.Date::new(2025, 6, 22), 72169.6017069879),
          (@time.Date::new(2025, 6, 23), 73372.4284021044),
          (@time.Date::new(2025, 6, 24), 73372.4284021044),
          (@time.Date::new(2025, 6, 25), 73372.4284021044),
          (@time.Date::new(2025, 6, 26), 0.0),
        ],
      },
      // floating starts on holiday
      {
        start_date: @time.Date::new(2027, 3, 26),
        end_date: @time.Date::new(2027, 6, 28),
        lookback_days: 0,
        observation_shift: false,
        lockout_days: 0,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @base.null(),
        telescopic_upper_cut: @base.null(),
        accruals: [
          (@time.Date::new(2027, 3, 26), 0.0),
          (@time.Date::new(2027, 3, 27), 1203.0671590612662), // 1d of interest
          (@time.Date::new(2027, 3, 28), 2.0 * 1203.0671590612662), // 2d of interest
          (@time.Date::new(2027, 3, 29), 3.0 * 1203.0671590612662), // 3d of interest
          (@time.Date::new(2027, 3, 30), 4812.4857244213899),
          (@time.Date::new(2027, 3, 31), 6015.914708716874),
          (@time.Date::new(2027, 6, 25), 110054.18406154988),
          (@time.Date::new(2027, 6, 26), 111270.41832775576),
          (@time.Date::new(2027, 6, 27), 112486.65259396384),
          (@time.Date::new(2027, 6, 28), 113702.88686016972),
          (@time.Date::new(2027, 6, 29), 113702.88686016972),
          (@time.Date::new(2027, 6, 30), 113702.88686016972),
          (@time.Date::new(2027, 7, 1), 0.0),
        ],
      },
      // floating ends on holiday
      {
        start_date: @time.Date::new(2027, 2, 26),
        end_date: @time.Date::new(2027, 3, 26),
        lookback_days: 0,
        observation_shift: false,
        lockout_days: 1,
        day_counter: @time.DayCounter::new(),
        telescopic_lower_cut: @time.Date::new(2027, 3, 25),
        telescopic_upper_cut: @time.Date::new(2027, 3, 26),
        accruals: [
          (@time.Date::new(2027, 3, 25), 32527.788409235647),
          (@time.Date::new(2027, 3, 26), 33734.551129034335), // only get 1d of interest
          (@time.Date::new(2027, 3, 31), 0.0),
        ],
      },
    ]
    let make_coupon = fn(
      entry : OvernightHolidayAccrualTestCase,
      telescopic_value_dates : Bool,
    ) -> @coupons_swaps.OvernightIndexedCoupon raise @base.QlError {
      let day_counter = if entry.day_counter.empty() {
        @indexes.InterestRateIndex::day_counter(vars.sofr)
      } else {
        entry.day_counter
      }
      vars.make_coupon(
        entry.start_date,
        entry.end_date,
        lookback_days=entry.lookback_days,
        lockout_days=entry.lockout_days,
        apply_observation_shift=entry.observation_shift,
        telescopic_value_dates~,
        payment_date=fed_calendar.advance(entry.end_date, 2, @time.Days),
        nominal=10000000.0,
        day_counter~,
      )
    }
    let check_accruals = fn(
      coupon : @coupons_swaps.OvernightIndexedCoupon,
      accruals : Array[(@time.Date, Double)],
      telescopic_lower_cut : @time.Date,
      telescopic_upper_cut : @time.Date,
    ) -> Unit raise {
      for accrual in accruals {
        let (date, expected) = accrual
        if date < telescopic_lower_cut || date >= telescopic_upper_cut {
          @testkit.assert_golden(
            @core.Coupon::accrued_amount(coupon, date),
            expected,
            atol=1.0e-8,
            rtol=0.0,
          )
        }
      }
    }
    for entry in cases {
      let coupon = make_coupon(entry, false)
      check_accruals(coupon, entry.accruals, @base.null(), @base.null())
      if coupon.canApplyTelescopicFormula() {
        let telescopic_coupon = make_coupon(entry, true)
        check_accruals(
          telescopic_coupon,
          entry.accruals,
          entry.telescopic_lower_cut,
          entry.telescopic_upper_cut,
        )
      }
    }
  })
}

///|
test "overnightindexedcoupon.cpp::testPastCouponRate" {
  with_overnight_coupon_vars(vars => {
    let coupon = vars.make_coupon(
      @time.Date::new(2021, 10, 18),
      @time.Date::new(2021, 11, 18),
    )
    let expected_rate = 0.000987136104
    let expected_amount = 10000.0 * expected_rate * 31.0 / 360.0
    @testkit.assert_golden(
      @core.Coupon::rate(coupon),
      expected_rate,
      atol=1.0e-12,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @core.CashFlow::amount(coupon),
      expected_amount,
      atol=1.0e-8,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testPastSpreadedCouponRate" {
  with_overnight_coupon_vars(vars => {
    let start = @time.Date::new(2021, 10, 18)
    let end = @time.Date::new(2021, 11, 18)
    let compounded = @coupons_swaps.OvernightIndexedCoupon::new(
      end,
      10000.0,
      start,
      end,
      vars.sofr,
      spread=0.0001,
      compound_spread_daily=true,
      rounding_precision=None,
    )
    let uncompounded = @coupons_swaps.OvernightIndexedCoupon::new(
      end,
      10000.0,
      start,
      end,
      vars.sofr,
      spread=0.0001,
      compound_spread_daily=false,
      rounding_precision=None,
    )
    let expected_rate = 0.0010871445057780704
    let expected_amount = 10000.0 * expected_rate * 31.0 / 360.0
    @testkit.assert_golden(
      @core.Coupon::rate(compounded),
      expected_rate,
      atol=1.0e-12,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @core.CashFlow::amount(compounded),
      expected_amount,
      atol=1.0e-8,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @core.Coupon::rate(uncompounded),
      0.0010871361040194164,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testRateWhenTodayIsHoliday" {
  with_overnight_coupon_vars(vars => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2021, 11, 20)))
    vars.link_flat_curve(0.0010)
    let coupon = vars.make_coupon(
      @time.Date::new(2021, 11, 10),
      @time.Date::new(2021, 12, 10),
    )
    let expected_rate = 0.000930035180
    let expected_amount = 10000.0 * expected_rate * 30.0 / 360.0
    @testkit.assert_golden(
      @core.Coupon::rate(coupon),
      expected_rate,
      atol=1.0e-12,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @core.CashFlow::amount(coupon),
      expected_amount,
      atol=1.0e-8,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testPastCouponRateWithLookback" {
  with_overnight_coupon_vars(vars => {
    let coupon = vars.make_coupon(
      @time.Date::new(2019, 7, 1),
      @time.Date::new(2019, 7, 15),
      lookback_days=5,
    )
    @testkit.assert_golden(
      @core.Coupon::rate(coupon),
      0.024781644454,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testPastCouponRateWithLookbackAndObservationShift" {
  with_overnight_coupon_vars(vars => {
    let coupon = vars.make_coupon(
      @time.Date::new(2019, 7, 1),
      @time.Date::new(2019, 7, 31),
      lookback_days=5,
      apply_observation_shift=true,
    )
    @testkit.assert_golden(
      @core.Coupon::rate(coupon),
      0.024603611707,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testPastCouponRateWithLockout" {
  with_overnight_coupon_vars(vars => {
    let coupon = vars.make_coupon(
      @time.Date::new(2019, 7, 1),
      @time.Date::new(2019, 7, 31),
      lockout_days=3,
    )
    let fixing_dates = coupon.fixingDates()
    let count = fixing_dates.length()
    let lockout_date = @time.Date::new(2019, 7, 25)
    assert_eq(fixing_dates[count - 4], lockout_date)
    assert_eq(fixing_dates[count - 3], lockout_date)
    assert_eq(fixing_dates[count - 2], lockout_date)
    assert_eq(fixing_dates[count - 1], lockout_date)
  })
}

///|
test "overnightindexedcoupon.cpp::testPastCouponRateWithLookbackObservationShiftAndLockout" {
  with_overnight_coupon_vars(vars => {
    let coupon = vars.make_coupon(
      @time.Date::new(2019, 7, 1),
      @time.Date::new(2019, 7, 31),
      lookback_days=5,
      lockout_days=3,
      apply_observation_shift=true,
    )
    @testkit.assert_golden(
      @core.Coupon::rate(coupon),
      0.024693783702,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testPartiallyAccruedAmountOfFutureCouponWithLookout" {
  with_overnight_coupon_vars(today=@time.Date::new(2019, 3, 12), vars => {
    vars.link_flat_curve(0.0250)
    let start = @time.Date::new(2019, 7, 1)
    let end = @time.Date::new(2019, 7, 15)
    let coupon = vars.make_coupon(start, end, lockout_days=2)
    let lockout_fixing = @curvebase.Index::fixing(
      vars.sofr,
      @time.Date::new(2019, 7, 10),
    )
    let curve = vars.forecast_curve.get()
    let expected_rate = (
        curve.discount(start) /
        curve.discount(@time.Date::new(2019, 7, 11)) *
        (1.0 + 1.0 / 360.0 * lockout_fixing) *
        (1.0 + 2.0 / 360.0 * lockout_fixing) -
        1.0
      ) *
      360.0 /
      13.0
    let accrual_date = @time.Date::new(2019, 7, 14)
    let expected_amount = @core.Coupon::nominal(coupon) *
      @core.Coupon::accrued_period(coupon, accrual_date) *
      expected_rate
    @testkit.assert_golden(
      @core.Coupon::accrued_amount(coupon, accrual_date),
      expected_amount,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testTelescopicFormulaWhenLookbackWithObservationShiftAndNoIndexFixingDelay" {
  with_overnight_coupon_vars(today=@time.Date::new(2019, 3, 12), vars => {
    vars.link_flat_curve(0.0250)
    let start = @time.Date::new(2019, 7, 1)
    let end = @time.Date::new(2019, 7, 15)
    let coupon = vars.make_coupon(
      start,
      end,
      lookback_days=3,
      apply_observation_shift=true,
    )
    let actual_rate = @core.Coupon::rate(coupon)
    let telescopic_coupon = vars.make_coupon(
      start,
      end,
      lookback_days=3,
      apply_observation_shift=true,
      telescopic_value_dates=true,
    )
    @testkit.assert_golden(
      actual_rate,
      @core.Coupon::rate(telescopic_coupon),
      atol=1.0e-12,
      rtol=0.0,
    )

    let curve = vars.forecast_curve.get()
    let expected_telescopic_rate = (
        curve.discount(@time.Date::new(2019, 6, 26)) /
        curve.discount(@time.Date::new(2019, 7, 10)) -
        1.0
      ) *
      360.0 /
      14.0
    @testkit.assert_golden(
      actual_rate,
      expected_telescopic_rate,
      atol=1.0e-12,
      rtol=0.0,
    )

    let fixing_dates = coupon.fixingDates()
    let dts = coupon.dt()
    let index = @coupons_swaps.FloatingRateCoupon::index(coupon)
    let mut factor = 1.0
    for i, fixing_date in fixing_dates {
      factor *= 1.0 + dts[i] * @curvebase.Index::fixing(index, fixing_date)
    }
    let expected_iterative_rate = (factor - 1.0) /
      @core.Coupon::accrual_period(coupon)
    @testkit.assert_golden(
      actual_rate,
      expected_iterative_rate,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testOvernightIndexedCouponPaymentBeforeAccrualEnd" {
  @observe.with_saved_settings(() => {
    let start = @time.Date::new(2025, 9, 18)
    @observe.Settings::set(evaluation_date=Some(start))
    let curve = @yield.FlatForward::with_rate(
      start,
      0.05,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    handle.link_to(Some(curve))
    let estr = @ibor.Estr::new(forwarding=handle).as_overnight_index()
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.WeekendsOnly::new()),
    )
    let end = calendar.advance_period(start, @time.Period::new(6, @time.Months))
    let payment = calendar.advance_period(
      end,
      @time.Period::new(-1, @time.Days),
    )
    assert_overnight_coupon_error(
      () => {
        @coupons_swaps.OvernightIndexedCoupon::new(
          payment,
          1.0,
          start,
          end,
          estr,
          rounding_precision=None,
        )
      },
      message="Payment date cannot be earlier than accrual end date",
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testRateComputationStartDateFixingHoliday" {
  with_overnight_coupon_vars(today=@time.Date::new(2025, 4, 16), vars => {
    vars.link_flat_curve(0.04)
    let coupon = vars.make_coupon(
      @time.Date::new(2025, 4, 21),
      @time.Date::new(2026, 4, 21),
      lookback_days=0,
      telescopic_value_dates=true,
      payment_date=@time.Date::new(2026, 4, 23),
      nominal=10000000.0,
      rate_computation_start_date=@time.Date::new(2025, 4, 18),
      rate_computation_end_date=@time.Date::new(2026, 4, 20),
    )
    let calendar = @curvebase.Index::fixing_calendar(vars.sofr)
    assert_true(calendar.is_holiday(coupon.rateComputationStartDate()))
    let start = @core.Coupon::accrual_start_date(coupon)
    @testkit.assert_golden(
      @core.Coupon::accrued_amount(coupon, vars.today),
      0.0,
      atol=1.0e-12,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @core.Coupon::accrued_amount(coupon, start),
      0.0,
      atol=1.0e-12,
      rtol=0.0,
    )
    let april_17 = @curvebase.Index::fixing(
      vars.sofr,
      @time.Date::new(2025, 4, 17),
    )
    let april_21 = @curvebase.Index::fixing(
      vars.sofr,
      @time.Date::new(2025, 4, 21),
    )
    let accrued = (
        (1.0 + april_17 * 3.0 / 360.0) * (1.0 + april_21 / 360.0) - 1.0
      ) /
      4.0 *
      @core.Coupon::nominal(coupon)
    @testkit.assert_golden(
      @core.Coupon::accrued_amount(coupon, start.add_days(1)),
      accrued,
      atol=1.0e-8,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedcoupon.cpp::testOvernightLegWeekendStub" {
  with_overnight_coupon_vars(today=@time.Date::new(2025, 4, 16), vars => {
    vars.link_flat_curve(0.04)
    let friday = @time.Date::new(2026, 3, 27)
    let saturday = @time.Date::new(2026, 3, 28)
    let monday = @time.Date::new(2026, 3, 30)
    let schedule = @schedules.Schedule::from_dates([friday, saturday, monday])
    let notional = 10000000.0
    let leg = @coupons_swaps.OvernightLeg::new(schedule, vars.sofr)
      .withNotional(notional)
      .build()
    assert_eq(leg.length(), 2)
    let one_day_interest = @curvebase.Index::fixing(vars.sofr, friday) /
      360.0 *
      notional
    let cases = [
      (friday, 0.0),
      (saturday, one_day_interest),
      (@time.Date::new(2026, 3, 29), one_day_interest),
      (monday, 2.0 * one_day_interest),
      (@time.Date::new(2026, 3, 31), 0.0),
    ]
    for entry in cases {
      let (date, expected) = entry
      @testkit.assert_golden(
        @core.CashFlows::accruedAmount(
          leg,
          include_settlement_date_flows=Some(true),
          settlement_date=date,
        ),
        expected,
        atol=1.0e-8,
        rtol=0.0,
      )
    }
  })
}

///|
fn with_overnight_leg_vars(
  run : (OvernightCouponTestVars, @coupons_swaps.OvernightLeg) -> Unit raise,
) -> Unit raise {
  with_overnight_coupon_vars(today=@time.Date::new(2025, 6, 1), vars => {
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(market=@calendars.GovernmentBond),
      ),
    )
    let schedule = @schedules.Schedule::new(
      @time.Date::new(2025, 7, 1),
      @time.Date::new(2026, 7, 1),
      @time.Period::new(3, @time.Months),
      calendar,
      @time.ModifiedFollowing,
      @time.ModifiedFollowing,
      @time.Forward,
      false,
    )
    // The upstream CommonVarsONLeg fixture supplies its own SOFR history.
    @curvebase.Index::clear_fixings(vars.sofr)
    overnight_coupon_add_fixings(vars.sofr, [
      (2025, 6, 2, 0.0435),
      (2025, 6, 3, 0.0432),
      (2025, 6, 4, 0.0428),
      (2025, 6, 5, 0.0429),
      (2025, 6, 6, 0.0429),
      (2025, 6, 9, 0.0429),
      (2025, 6, 10, 0.0428),
      (2025, 6, 11, 0.0428),
      (2025, 6, 12, 0.0428),
      (2025, 6, 13, 0.0428),
      (2025, 6, 16, 0.0432),
      (2025, 6, 17, 0.0431),
      (2025, 6, 18, 0.0428),
      (2025, 6, 20, 0.0429),
      (2025, 6, 23, 0.0429),
      (2025, 6, 24, 0.0430),
      (2025, 6, 25, 0.0436),
      (2025, 6, 26, 0.0440),
      (2025, 6, 27, 0.0439),
      (2025, 6, 30, 0.0445),
      (2025, 7, 1, 0.0444),
      (2025, 7, 2, 0.0440),
      (2025, 7, 3, 0.0435),
      (2025, 7, 7, 0.0433),
      (2025, 7, 8, 0.0434),
      (2025, 7, 9, 0.0432),
      (2025, 7, 10, 0.0431),
      (2025, 7, 11, 0.0431),
      (2025, 7, 14, 0.0433),
      (2025, 7, 15, 0.0437),
      (2025, 7, 16, 0.0434),
      (2025, 7, 17, 0.0434),
      (2025, 7, 18, 0.0430),
      (2025, 7, 21, 0.0428),
      (2025, 7, 22, 0.0428),
      (2025, 7, 23, 0.0428),
      (2025, 7, 24, 0.0430),
      (2025, 7, 25, 0.0436),
      (2025, 7, 28, 0.0436),
      (2025, 7, 29, 0.0436),
      (2025, 7, 30, 0.0432),
      (2025, 7, 31, 0.0439),
      (2025, 8, 1, 0.0434),
    ])
    let leg = @coupons_swaps.OvernightLeg::new(schedule, vars.sofr)
      .withNotional(1000000.0)
      .withPaymentDayCounter(day_counter)
    run(vars, leg)
  })
}

///|
fn OvernightCouponTestVars::link_leg_forecast_curve(
  self : OvernightCouponTestVars,
) -> Unit raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.UnitedStates::new(market=@calendars.SOFR)),
  )
  let cubic = @interpolations.Cubic::new()
  let interpolator = @interpolations.InterpolationFactory::with_update_flag((
    times,
    rates,
    update,
  ) => cubic.interpolate(times, rates, update~))
  let curve : &@yield.YieldTermStructure = @yield.ZeroCurve::new(
    [
      self.today,
      @time.Date::new(2025, 7, 30),
      @time.Date::new(2025, 8, 29),
      @time.Date::new(2025, 9, 30),
      @time.Date::new(2025, 12, 30),
      @time.Date::new(2026, 3, 30),
      @time.Date::new(2026, 6, 30),
    ],
    [0.0434, 0.0436, 0.0431, 0.0413, 0.0390, 0.0370, 0.0348],
    @daycounters.Actual360::new().to_day_counter(),
    calendar~,
    interpolator~,
  )
  @curvebase.TermStructure::enable_extrapolation(curve)
  self.forecast_curve.link_to(Some(curve))
}

///|
fn require_overnight_leg_coupon(
  cashflow : &@core.CashFlow,
) -> @coupons_swaps.OvernightIndexedCoupon raise {
  match @coupons_swaps.as_overnight_indexed_coupon(cashflow) {
    Some(coupon) => coupon
    None => fail("Expected an OvernightIndexedCoupon in the leg")
  }
}

///|
test "overnightindexedcoupon.cpp::testOvernightLegBasicFunctionality" {
  with_overnight_leg_vars((vars, builder) => {
    vars.link_flat_curve(0.0010)
    let leg = builder.build()
    assert_eq(leg.length(), 4)
    for cashflow in leg {
      let coupon = require_overnight_leg_coupon(cashflow)
      assert_eq(@core.Coupon::nominal(coupon), 1000000.0)
      assert_true(coupon.averagingMethod() == @core.Compound)
      assert_eq(coupon.lockoutDays(), 0)
      assert_false(coupon.applyObservationShift())
    }
  })
}

///|
test "overnightindexedcoupon.cpp::testOvernightLegWithLookback" {
  with_overnight_leg_vars((vars, builder) => {
    vars.link_flat_curve(0.0010)
    let lookback_days = 5
    let leg = builder.withLookbackDays(lookback_days).build()
    for cashflow in leg {
      let coupon = require_overnight_leg_coupon(cashflow)
      let fixing_days = @coupons_swaps.FloatingRateCoupon::fixingDays(coupon)
      let index = @coupons_swaps.FloatingRateCoupon::index(coupon)
      assert_true(
        fixing_days == lookback_days ||
        fixing_days == @indexes.InterestRateIndex::fixing_days(index),
      )
    }
  })
}

///|
test "overnightindexedcoupon.cpp::testOvernightLegWithLockout" {
  with_overnight_leg_vars((vars, builder) => {
    vars.link_flat_curve(0.0010)
    let lockout_days = 3
    let leg = builder.withLockoutDays(lockout_days).build()
    for cashflow in leg {
      let coupon = require_overnight_leg_coupon(cashflow)
      assert_eq(coupon.lockoutDays(), lockout_days)
    }
  })
}

///|
test "overnightindexedcoupon.cpp::testOvernightLegWithObservationShift" {
  with_overnight_leg_vars((vars, builder) => {
    vars.link_flat_curve(0.0010)
    let leg = builder.withObservationShift().build()
    for cashflow in leg {
      let coupon = require_overnight_leg_coupon(cashflow)
      assert_true(coupon.applyObservationShift())
    }
  })
}

///|
test "overnightindexedcoupon.cpp::testOvernightLegWithGearingsAndSpreads" {
  with_overnight_leg_vars((vars, builder) => {
    vars.link_leg_forecast_curve()
    let gearings = [1.0, 1.25, 2.0, 0.5]
    let spreads = [0.0001, 0.0001, 0.0002, 0.0002]
    let leg = builder.withGearings(gearings).withSpreads(spreads).build()
    assert_eq(leg.length(), 4)
    for i, cashflow in leg {
      let coupon = require_overnight_leg_coupon(cashflow)
      @testkit.assert_close_percent(
        @coupons_swaps.FloatingRateCoupon::gearing(coupon),
        gearings[i],
        1.0e-12,
      )
      @testkit.assert_close_percent(
        @coupons_swaps.FloatingRateCoupon::spread(coupon),
        spreads[i],
        1.0e-12,
      )
    }
  })
}

///|
test "overnightindexedcoupon.cpp::testOvernightLegNPV" {
  with_overnight_leg_vars((vars, builder) => {
    vars.link_leg_forecast_curve()
    let leg = builder.withLockoutDays(3).withTelescopicValueDates().build()
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let discount_curve = @yield.FlatForward::with_settlement_days_rate(
      0,
      calendar,
      0.0015,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let mut npv = 0.0
    for cashflow in leg {
      let amount = @core.CashFlow::amount(cashflow)
      let payment = @observe.Event::date(cashflow)
      npv += amount * discount_curve.discount(payment)
    }
    @testkit.assert_golden(npv, 34883.949669756257, atol=1.0e-8, rtol=0.0)
  })
}

///|
test "overnightindexedcoupon.cpp::testOvernightLegSimpleAveraging" {
  with_overnight_leg_vars((vars, builder) => {
    vars.link_flat_curve(0.0010)
    let leg = builder.withAveragingMethod(@core.Simple).build()
    for cashflow in leg {
      let coupon = require_overnight_leg_coupon(cashflow)
      assert_true(coupon.averagingMethod() == @core.Simple)
    }
  })
}

///|
test "overnightindexedcoupon.cpp::testOvernightLegErrorConditions" {
  with_overnight_leg_vars((vars, builder) => {
    vars.link_flat_curve(0.0010)
    let builder = builder.withAveragingMethod(@core.Simple)
    let message = "Cannot price an overnight coupon with simple averaging with lookback or lockout."
    assert_overnight_coupon_error(
      () => builder.withLookbackDays(5).build(),
      message~,
    )
    assert_overnight_coupon_error(
      () => builder.withLookbackDays(@base.null()).withLockoutDays(3).build(),
      message~,
    )
    assert_overnight_coupon_error(
      () => builder.withLockoutDays(0).withObservationShift().build(),
      message~,
    )
  })
}
