///|
test "AssetSwapHelper accepts a spread handle and follows its relinks" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 1, 2)))
    let spread = @quotes.make_quote_handle(0.01)
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let period = @time.Period::new(6, @time.Months)
    let day_count = @daycounters.Actual365Fixed::new().to_day_counter()
    let helper = @credit.AssetSwapHelper::new(
      spread,
      @time.Period::new(1, @time.Years),
      0,
      calendar,
      period,
      @time.Unadjusted,
      day_count,
      period,
      @time.Unadjusted,
      day_count,
      0.4,
      @observe.Handle::new(@observe.Observable::node),
    )
    assert_eq(
      @termstructures.BootstrapHelper::quote(helper).get().value(),
      0.01,
    )
    spread.link_to(Some(@quotes.SimpleQuote::new(Some(0.02))))
    assert_eq(
      @termstructures.BootstrapHelper::quote(helper).get().value(),
      0.02,
    )
  })
}

///|
test "AssetSwapHelper keeps its coupon across date synchronization and yield moves" {
  @observe.with_saved_settings(() => {
    let d0 = @time.Date::new(2026, 1, 2)
    let d1 = @time.Date::new(2026, 1, 5)
    @observe.Settings::set(evaluation_date=Some(d0))
    let day_count = @daycounters.Actual365Fixed::new().to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let period = @time.Period::new(6, @time.Months)
    let tenor = @time.Period::new(1, @time.Years)
    let yield_quote = @quotes.SimpleQuote::new(Some(0.03))
    let yield_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days(
      0,
      calendar,
      @quotes.quote_handle(yield_quote),
      day_count,
    )
    let yield_handle = @observe.Handle::new(@observe.Observable::node)
    yield_handle.link_to(Some(yield_curve))
    let default_curve : &@credit_ts.DefaultProbabilityTermStructure = @credit_ts.InterpolatedHazardRateCurve::new(
      [d0, d0.add_period(@time.Period::new(2, @time.Years))],
      [0.2, 0.2],
      day_count,
    )
    let replacement : &@credit_ts.DefaultProbabilityTermStructure = @credit_ts.FlatHazardRate::with_reference_date(
      d0,
      Value(0.07),
      day_count,
    )
    let helper = @credit.AssetSwapHelper::new(
      @quotes.make_quote_handle(0.01),
      tenor,
      0,
      calendar,
      period,
      @time.Unadjusted,
      day_count,
      period,
      @time.Unadjusted,
      day_count,
      0.4,
      yield_handle,
    )
    let reference_swap = fn(
      start : @time.Date,
      curve : &@credit_ts.DefaultProbabilityTermStructure,
    ) raise {
      let schedule = @schedules.Schedule::new(
        start,
        start.add_period(tenor),
        period,
        calendar,
        @time.Unadjusted,
        @time.Unadjusted,
        @time.Forward,
        false,
      )
      let probability = @observe.Handle::new(@observe.Observable::node)
      probability.link_to(Some(curve))
      @credit.RiskyAssetSwap::new(
        true, 100.0, schedule, schedule, day_count, day_count, 0.01, 0.4, yield_handle,
        probability,
      )
    }
    helper.setTermStructure(Some(default_curve))
    assert_eq(
      helper.impliedQuote(),
      reference_swap(d0, default_curve).fairSpread(),
    )
    @observe.Settings::set(evaluation_date=Some(d1))
    let rolled = reference_swap(d1, default_curve)
    assert_eq(helper.impliedQuote(), rolled.fairSpread())
    yield_quote.set_value(0.08)
    let locked_spread = rolled.fairSpread()
    assert_true(locked_spread != reference_swap(d1, default_curve).fairSpread())
    @termstructures.RelativeDateBootstrapHelper::synchronize_dates(helper)
    assert_eq(helper.impliedQuote(), locked_spread)
    assert_eq(@termstructures.BootstrapHelper::earliest_date(helper), d1)
    helper.update()
    @termstructures.BootstrapHelper::update(helper)
    @termstructures.RelativeDateBootstrapHelper::update(helper)
    assert_eq(
      @termstructures.BootstrapHelper::implied_quote(helper),
      locked_spread,
    )

    helper.setTermStructure(Some(replacement))
    assert_eq(
      helper.impliedQuote(),
      reference_swap(d1, replacement).fairSpread(),
    )
    let d2 = d1.add_days(4)
    @observe.Settings::set(evaluation_date=Some(d2))
    @termstructures.BootstrapHelper::set_term_structure(
      helper,
      Some(default_curve),
    )
    let relinked = reference_swap(d2, default_curve)
    assert_eq(helper.impliedQuote(), relinked.fairSpread())
    yield_quote.set_value(0.04)
    assert_eq(
      @termstructures.BootstrapHelper::latest_date(helper),
      d2.add_period(tenor),
    )
    assert_eq(helper.impliedQuote(), relinked.fairSpread())
  })
}
