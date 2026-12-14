// Ported from QuantLib v1.44 test-suite/multipleresetsswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Zain Mughal
// Copyright (C) 2026 Kyrylo Protsenko

///|
struct MultipleResetsSwapVars {
  today : @time.Date
  calendar : @time.Calendar
  day_count : @time.DayCounter
  euribor3m : @indexes.IborIndex
}

///|
fn multiple_resets_yield_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(value => @observe.Observable::node(value))
  handle.link_to(Some(curve))
  handle
}

///|
fn with_multiple_resets_swap_vars(
  run : (MultipleResetsSwapVars) -> Unit raise,
) -> Unit raise {
  @testkit.with_saved_settings(() => {
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let today = calendar.adjust(@time.Date::new(2024, 1, 15))
    @observe.Settings::set(evaluation_date=Some(today))
    let day_count = @daycounters.Actual365Fixed::new().to_day_counter()
    let forwarding = multiple_resets_yield_handle(
      @yield.FlatForward::with_rate(today, 0.05, day_count),
    )
    let euribor3m = @ibor.Euribor3M::new(forwarding~).as_ibor_index()
    let name = @curvebase.Index::name(euribor3m)
    let manager = @curvebase.IndexManager::instance()
    let saved = if manager.has_history(name) {
      Some(manager.get_history(name))
    } else {
      None
    }
    defer (match saved {
      Some(history) => manager.set_history(name, history)
      None => @curvebase.Index::clear_fixings(euribor3m)
    })
    @curvebase.Index::clear_fixings(euribor3m)
    @curvebase.Index::add_fixing(euribor3m, @time.Date::new(2024, 1, 11), 0.05)
    run({ today, calendar, day_count, euribor3m, })
  })
}

///|
fn MultipleResetsSwapVars::builder(
  self : Self,
) -> @builders.MakeMultipleResetsSwap {
  @builders.MakeMultipleResetsSwap::new(
    @time.Period::new(2, @time.Years),
    self.euribor3m,
    2,
  )
  .with_settlement_days(0U)
  .with_nominal(1.0e6)
}

///|
test "multipleresetsswap.cpp::testFairRate" {
  with_multiple_resets_swap_vars(vars => {
    let swap = vars.builder().with_fixed_rate(0.06).build()
    let fair = @swapbase.FixedVsFloatingSwap::fair_rate(swap)
    assert_false(@base.is_null(fair))
    let fair_swap = vars.builder().with_fixed_rate(fair).build()
    @testkit.assert_golden(
      @valuation.Instrument::npv(fair_swap),
      0.0,
      atol=1.0e-8,
      rtol=0.0,
    )
    let npv_check = @swapbase.FixedVsFloatingSwap::fixed_leg_npv(swap) +
      @swapbase.FixedVsFloatingSwap::floating_leg_npv(swap)
    @testkit.assert_golden(
      npv_check - @valuation.Instrument::npv(swap),
      0.0,
      atol=1.0e-10,
      rtol=0.0,
    )
    let auto_fair = vars.builder().build()
    @testkit.assert_golden(
      @valuation.Instrument::npv(auto_fair),
      0.0,
      atol=1.0e-8,
      rtol=0.0,
    )
  })
}

///|
test "multipleresetsswap.cpp::testConsistencyWithLeg" {
  with_multiple_resets_swap_vars(vars => {
    for swap_type in [@swapbase.Payer, @swapbase.Receiver] {
      let swap = vars
        .builder()
        .with_fixed_rate(0.05)
        .with_type(swap_type)
        .build()
      let leg_sum = @swapbase.FixedVsFloatingSwap::fixed_leg_npv(swap) +
        @swapbase.FixedVsFloatingSwap::floating_leg_npv(swap)
      @testkit.assert_golden(
        leg_sum - @valuation.Instrument::npv(swap),
        0.0,
        atol=1.0e-10,
        rtol=0.0,
      )
    }
  })
}

///|
test "multipleresetsswap.cpp::testAveragingVsCompounding" {
  with_multiple_resets_swap_vars(vars => {
    let compound = vars
      .builder()
      .with_fixed_rate(0.05)
      .with_averaging_method(@core.Compound)
      .build()
    let average = vars
      .builder()
      .with_fixed_rate(0.05)
      .with_averaging_method(@core.Simple)
      .build()
    let difference = @swapbase.FixedVsFloatingSwap::fair_rate(compound) -
      @swapbase.FixedVsFloatingSwap::fair_rate(average)
    assert_true(difference.abs() > 1.0e-10)
  })
}

///|
test "multipleresetsswap.cpp::testPaymentLagPreservedOnConversion" {
  with_multiple_resets_swap_vars(vars => {
    let base_swap = vars.builder().with_fixed_rate(0.05).build()
    let payment_lag = 3
    let lagged = @swaps.MultipleResetsSwap::new(
      @swapbase.Payer,
      1.0e6,
      @swapbase.FixedVsFloatingSwap::fixed_schedule(base_swap),
      0.05,
      @swapbase.FixedVsFloatingSwap::fixed_day_count(base_swap),
      base_swap.fullResetSchedule(),
      vars.euribor3m,
      base_swap.resetsPerCoupon(),
      spread=0.0,
      averaging_method=@core.Compound,
      payment_lag~,
      payment_calendar=vars.calendar,
    )
    let converted = @swaps.NonstandardSwap::from_vanilla(lagged)
    assert_eq(converted.paymentLag(), payment_lag)
    assert_true(converted.paymentCalendar().equal(vars.calendar))
    let fixed = converted.fixedLeg()
    let floating = converted.floatingLeg()
    let lagged_fixed = @swapbase.FixedVsFloatingSwap::fixed_leg(lagged)
    let lagged_floating = @swapbase.FixedVsFloatingSwap::floating_leg(lagged)
    assert_eq(fixed.length(), lagged_fixed.length())
    assert_eq(floating.length(), lagged_floating.length())
    for i, cashflow in fixed {
      assert_eq(
        @observe.Event::date(cashflow),
        @observe.Event::date(lagged_fixed[i]),
      )
    }
    for i, cashflow in floating {
      assert_eq(
        @observe.Event::date(cashflow),
        @observe.Event::date(lagged_floating[i]),
      )
    }
  })
}

///|
test "multipleresetsswap.cpp::testRateHelper" {
  with_multiple_resets_swap_vars(vars => {
    let input_rate = 0.05
    let tenors = [
      @time.Period::new(1, @time.Years),
      @time.Period::new(2, @time.Years),
      @time.Period::new(3, @time.Years),
    ]
    let helpers : Array[&@termstructures.BootstrapHelper] = []
    for tenor in tenors {
      let quote = @quotes.make_quote_handle(input_rate)
      helpers.push(
        @helpers.MultipleResetsSwapRateHelper::new(
          0U,
          tenor,
          @quotes.ExistingHandle(quote),
          vars.euribor3m,
          2,
        ),
      )
    }
    let curve = @piecewise.PiecewiseYieldCurve::new(
      vars.today,
      helpers,
      vars.day_count,
      traits=@piecewise.Discount,
      interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
    )
    let bootstrapped = multiple_resets_yield_handle(curve)
    let index = @ibor.Euribor3M::new(forwarding=bootstrapped).as_ibor_index()
    for tenor in tenors {
      let check = @builders.MakeMultipleResetsSwap::new(tenor, index, 2)
        .with_fixed_rate(0.0)
        .with_settlement_days(0U)
        .with_nominal(1.0e6)
        .with_discounting_term_structure(bootstrapped)
        .build()
      let implied = @swapbase.FixedVsFloatingSwap::fair_rate(check)
      @testkit.assert_golden(implied - input_rate, 0.0, atol=1.0e-6, rtol=0.0)
    }
  })
}

///|
test "multipleresetsswap.cpp::testRateHelperSwap" {
  with_multiple_resets_swap_vars(vars => {
    let helper = @helpers.MultipleResetsSwapRateHelper::new(
      0U,
      @time.Period::new(2, @time.Years),
      @quotes.ExistingHandle(@quotes.make_quote_handle(0.05)),
      vars.euribor3m,
      2,
    )
    let swap = helper.swap()
    assert_eq(
      @swapbase.Swap::start_date(swap),
      @termstructures.BootstrapHelper::earliest_date(helper),
    )
    assert_eq(@swapbase.FixedVsFloatingSwap::floating_leg(swap).length(), 4)
    let next_date = vars.calendar.advance_period(
      vars.today,
      @time.Period::new(1, @time.Years),
    )
    @observe.Settings::set(evaluation_date=Some(next_date))
    let rebuilt = helper.swap()
    assert_false(physical_equal(rebuilt, swap))
    assert_eq(
      @swapbase.Swap::start_date(rebuilt),
      @termstructures.BootstrapHelper::earliest_date(helper),
    )
  })
}

///|
test "multipleresetsswap.cpp::testMaturityOnHoliday" {
  with_multiple_resets_swap_vars(vars => {
    let tenor = @time.Period::new(4, @time.Years)
    let swap = @builders.MakeMultipleResetsSwap::new(tenor, vars.euribor3m, 2)
      .with_fixed_rate(0.05)
      .with_settlement_days(0U)
      .build()
    assert_eq(@swapbase.FixedVsFloatingSwap::floating_leg(swap).length(), 8)
    assert_eq(@swapbase.FixedVsFloatingSwap::fixed_leg(swap).length(), 8)
    assert_eq(
      @swapbase.FixedVsFloatingSwap::fixed_schedule(swap).start_date(),
      vars.today,
    )
    assert_eq(
      @swapbase.FixedVsFloatingSwap::floating_schedule(swap).start_date(),
      vars.today,
    )
    assert_eq(@swapbase.Swap::maturity_date(swap), @time.Date::new(2028, 1, 17))
    let single = @builders.MakeMultipleResetsSwap::new(tenor, vars.euribor3m, 1)
      .with_fixed_rate(0.05)
      .with_settlement_days(0U)
      .build()
    assert_eq(@swapbase.FixedVsFloatingSwap::floating_leg(single).length(), 16)
    assert_eq(@swapbase.FixedVsFloatingSwap::fixed_leg(single).length(), 16)
    let fixed_schedule = @swapbase.FixedVsFloatingSwap::fixed_schedule(single)
    assert_eq(fixed_schedule.start_date(), vars.today)
    assert_eq(fixed_schedule.at(1), @time.Date::new(2024, 4, 15))
  })
}

///|
test "multipleresetsswap.cpp::testRateHelperLastRelevantDate" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2016, 1, 6)
    @observe.Settings::set(evaluation_date=Some(today))
    let index = @ibor.Euribor3M::new().as_ibor_index()
    let helper = @helpers.MultipleResetsSwapRateHelper::new(
      2U,
      @time.Period::new(1, @time.Years),
      @quotes.Value(0.02),
      index,
      2,
    )
    let swap = helper.swap()
    guard @swapbase.FixedVsFloatingSwap::floating_leg(swap) is [.., cashflow] &&
      @coupons_swaps.as_multiple_resets_coupon(cashflow) is Some(last_coupon) else {
      fail(
        "expected the last floating cash flow to be a multiple-resets coupon",
      )
    }
    guard @coupons_swaps.MultipleResetsCoupon::fixingDates(last_coupon)
      is [.., fixing_date] else {
      fail("expected a fixing date in the last coupon")
    }
    let last_fixing_end_date = index.maturity_date(
      index.value_date(fixing_date),
    )
    let latest_relevant_date = @termstructures.BootstrapHelper::latest_relevant_date(
      helper,
    )
    assert_true(latest_relevant_date >= last_fixing_end_date)
    assert_eq(
      @termstructures.BootstrapHelper::maturity_date(helper),
      @swapbase.Swap::maturity_date(swap),
    )
    let curve = @piecewise.PiecewiseYieldCurve::new(
      today,
      [helper as &@termstructures.BootstrapHelper],
      @daycounters.Actual365Fixed::new().to_day_counter(),
      traits=@piecewise.Discount,
      interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
    )
    ignore(@yield.YieldTermStructure::discount_time(curve, 1.0))
  })
}
