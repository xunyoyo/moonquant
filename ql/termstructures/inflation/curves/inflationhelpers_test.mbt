// Ported from QuantLib v1.44 ql/termstructures/inflation/inflationhelpers.hpp.
// Ported from QuantLib v1.44 ql/termstructures/inflation/inflationhelpers.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2009 Chris Kenyon
// Copyright (C) 2007 StatPro Italia srl

///|
test "inflation helpers synchronize relative swap dates and retain explicit starts" {
  with_inflation_test_settings(() => {
    let (start, _, _, zero) = inflation_test_setup()
    let end = date(16, 8, 2009)
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let dc = @daycounters.Actual360::new().to_day_counter()
    let yoy = @inflation.YoYInflationIndex::from_underlying(zero)
    let nominal = nominal_inflation_test_curve()
    let quote = @quotes.handle_from_variant(Value(0.03))
    let fixed_zero = @curves.ZeroCouponInflationSwapHelper::with_start_date(
      quote,
      months(3),
      start,
      end,
      calendar,
      @time.Unadjusted,
      dc,
      zero,
      @inflation.Linear,
    )
    let moving_zero = @curves.ZeroCouponInflationSwapHelper::new(
      quote,
      months(3),
      end,
      calendar,
      @time.Unadjusted,
      dc,
      zero,
      @inflation.Linear,
    )
    let fixed_yoy = @curves.YearOnYearInflationSwapHelper::with_start_date(
      quote,
      months(3),
      start,
      end,
      calendar,
      @time.Unadjusted,
      dc,
      yoy,
      @inflation.Linear,
      nominal,
    )
    let moving_yoy = @curves.YearOnYearInflationSwapHelper::new(
      quote,
      months(3),
      end,
      calendar,
      @time.Unadjusted,
      dc,
      yoy,
      @inflation.Linear,
      nominal,
    )
    let zero_base = @curves.ZeroCouponInflationSwapHelperBehavior::zero_coupon_inflation_swap_helper_base(
      moving_zero,
    )
    let yoy_base = @curves.YearOnYearInflationSwapHelperBehavior::year_on_year_inflation_swap_helper_base(
      moving_yoy,
    )
    let initial_zero = zero_base.swap()
    let initial_yoy = yoy_base.swap()
    let next = start.add_days(1)
    @observe.Settings::set(evaluation_date=Some(next))
    assert_eq(moving_zero.swap().start_date(), next)
    assert_eq(moving_yoy.swap().fixedSchedule().start_date(), next)
    assert_eq(fixed_zero.swap().start_date(), start)
    assert_eq(fixed_yoy.swap().fixedSchedule().start_date(), start)
    assert_false(physical_equal(zero_base.swap(), initial_zero))
    assert_false(physical_equal(yoy_base.swap(), initial_yoy))
    assert_true(physical_equal(zero_base.swap(), moving_zero.swap()))
    assert_true(physical_equal(yoy_base.swap(), moving_yoy.swap()))

    // Only the replacement instruments have a forecasting curve.
    let dates = [zero.last_fixing_date(), end]
    fixed_zero.setTermStructure(
      Some(
        @curves.InterpolatedZeroInflationCurve::new(
          start,
          dates,
          [0.03, 0.03],
          @time.Monthly,
          dc,
        ),
      ),
    )
    fixed_yoy.setTermStructure(
      Some(
        @curves.InterpolatedYoYInflationCurve::new(
          start,
          dates,
          [0.04, 0.04],
          @time.Monthly,
          dc,
        ),
      ),
    )
    zero_base.set_swap(fixed_zero.swap())
    yoy_base.set_swap(fixed_yoy.swap())
    assert_true(physical_equal(moving_zero.swap(), fixed_zero.swap()))
    assert_true(physical_equal(moving_yoy.swap(), fixed_yoy.swap()))
    assert_eq(moving_zero.impliedQuote(), fixed_zero.swap().fair_rate())
    assert_eq(moving_yoy.impliedQuote(), fixed_yoy.swap().fairRate())
    let following = next.add_days(1)
    @observe.Settings::set(evaluation_date=Some(following))
    @termstructures.BootstrapHelper::update(moving_zero)
    @termstructures.BootstrapHelper::update(moving_yoy)
    assert_eq(zero_base.swap().start_date(), following)
    assert_eq(yoy_base.swap().fixedSchedule().start_date(), following)
    for
      helper in [
        fixed_zero as &@termstructures.BootstrapHelper,
        moving_zero as &@termstructures.BootstrapHelper,
        fixed_yoy as &@termstructures.BootstrapHelper,
        moving_yoy as &@termstructures.BootstrapHelper,
      ] {
      assert_eq(helper.earliest_date(), date(1, 5, 2009))
      assert_eq(helper.latest_relevant_date(), date(1, 6, 2009))
    }
  })
}

///|
test "inflation helpers use interpolation and pillar choice to select fixing dates" {
  with_inflation_test_settings(() => {
    let start = set_date(20, 2, 2026)
    let maturity = date(20, 2, 2028)
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let dc = @daycounters.Actual360::new().to_day_counter()
    let index = @inflation_indexes.USCPI::new().as_zero_inflation_index()
    let quote = @quotes.handle_from_variant(Value(0.03))
    let make = (interpolation, pillar, custom_pillar_date) => {
      @curves.ZeroCouponInflationSwapHelper::with_start_date(
        quote,
        months(3),
        start,
        maturity,
        calendar,
        @time.Unadjusted,
        dc,
        index,
        interpolation,
        pillar~,
        custom_pillar_date~,
      )
    }
    let first = date(1, 11, 2027)
    let last = date(1, 12, 2027)
    let custom = date(20, 11, 2027)
    let invalid = date(2, 12, 2027)
    let flat = make(@inflation.Flat, @termstructures.CustomDate, invalid)
    assert_eq(@termstructures.BootstrapHelper::pillar_date(flat), first)
    let maturity_pillar = make(
      @inflation.Linear,
      @termstructures.MaturityDate,
      first,
    )
    assert_eq(
      @termstructures.BootstrapHelper::pillar_date(maturity_pillar),
      last,
    )
    let relevant_pillar = make(
      @inflation.Linear,
      @termstructures.LastRelevantDate,
      first,
    )
    assert_eq(
      @termstructures.BootstrapHelper::pillar_date(relevant_pillar),
      last,
    )
    let custom_pillar = make(
      @inflation.Linear,
      @termstructures.CustomDate,
      custom,
    )
    assert_eq(
      @termstructures.BootstrapHelper::pillar_date(custom_pillar),
      custom,
    )
    let result = Ok(
      make(@inflation.Linear, @termstructures.CustomDate, invalid),
    ) catch {
      error => Err(error)
    }
    guard result is Err(error) else {
      fail("expected custom pillar validation")
    }
    assert_true(error.message().contains("must be before or equal"))
  })
}
