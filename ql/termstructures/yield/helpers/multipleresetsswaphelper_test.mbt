// Ported from QuantLib v1.44 ql/termstructures/yield/multipleresetsswaphelper.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Zain Mughal

///|
test "multiple-resets helper bootstraps through the final fixing maturity" {
  @observe.with_saved_settings(() => {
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
    let maturity = @swapbase.Swap::maturity_date(swap)
    let last_fixing_maturity = @time.Date::new(2017, 1, 10)
    assert_eq(maturity, @time.Date::new(2017, 1, 9))
    assert_eq(@termstructures.BootstrapHelper::maturity_date(helper), maturity)
    assert_eq(
      @termstructures.BootstrapHelper::latest_date(helper),
      last_fixing_maturity,
    )
    assert_eq(
      @termstructures.BootstrapHelper::latest_relevant_date(helper),
      last_fixing_maturity,
    )
    assert_eq(
      @termstructures.BootstrapHelper::pillar_date(helper),
      last_fixing_maturity,
    )

    let curve = @piecewise.PiecewiseYieldCurve::new(
      today,
      [helper as &@termstructures.BootstrapHelper],
      @daycounters.Actual365Fixed::new().to_day_counter(),
      traits=@piecewise.Discount,
      interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
    )
    let _ = curve.nodes()
    @testkit.assert_golden(helper.impliedQuote(), 0.02, atol=1.0e-12, rtol=0.0)

    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2016, 1, 7)))
    let rebuilt_swap = helper.swap()
    assert_false(physical_equal(rebuilt_swap, swap))
    assert_eq(
      @swapbase.Swap::start_date(rebuilt_swap),
      @termstructures.BootstrapHelper::earliest_date(helper),
    )
    assert_eq(
      @swapbase.Swap::start_date(rebuilt_swap),
      @time.Date::new(2016, 1, 11),
    )
  })
}

///|
test "multiple-resets helper prices with a separate discount curve" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2024, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let discount_curve = @yield.FlatForward::new(
      today,
      @quotes.make_quote_handle(0.02),
      day_counter=dc,
    )
    let discount = test_yield_handle(discount_curve)
    let index = @ibor.Euribor3M::new().as_ibor_index()
    let tenor = @time.Period::new(2, @time.Years)
    let helper = @helpers.MultipleResetsSwapRateHelper::new(
      4U,
      tenor,
      @quotes.Value(0.05),
      index,
      2,
      discounting_curve=discount,
      averaging_method=@core.Simple,
      spread=0.001,
      fixed_frequency=@time.Annual,
      fixed_day_count=dc,
      fixed_convention=@time.Following,
    )
    let failure = Ok(helper.impliedQuote()) catch { error => Err(error) }
    guard failure is Err(error) else {
      fail("expected an error before linking the forwarding curve")
    }
    assert_true(error.message().contains("term structure not set"))

    for rate in [0.05, 0.06] {
      let forward = @yield.FlatForward::new(
        today,
        @quotes.make_quote_handle(rate),
        day_counter=dc,
      )
      helper.setTermStructure(Some(forward))
      let expected_swap = @builders.MakeMultipleResetsSwap::new(
          tenor,
          index.clone(test_yield_handle(forward)),
          2,
        )
        .with_fixed_rate(0.0)
        .with_settlement_days(4U)
        .with_fixed_leg_frequency(@time.Annual)
        .with_fixed_leg_day_count(dc)
        .with_fixed_leg_convention(@time.Following)
        .with_floating_leg_spread(0.001)
        .with_averaging_method(@core.Simple)
        .with_discounting_term_structure(discount)
        .build()
      @testkit.assert_golden(
        helper.impliedQuote(),
        @swapbase.FixedVsFloatingSwap::fair_rate(expected_swap),
        atol=1.0e-12,
        rtol=0.0,
      )
    }
  })
}
