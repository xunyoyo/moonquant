///|
test "historical forwards compare successive usable dates" {
  @observe.with_saved_settings(() => {
    let start = @time.Date::new(2024, 1, 1)
    @observe.Settings::set(
      evaluation_date=Some(start),
      enforces_todays_historic_fixings=false,
    )
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let initial_gap = @time.Period::new(0, @time.Days)
    let index = @indexes.IborIndex::new(
      "HistoricalForwardDeposit",
      @time.Period::new(1, @time.Months),
      0,
      Default::default(),
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      @time.Following,
      false,
      day_counter,
    )
    defer (try! @curvebase.Index::clear_fixings(index))
    for (day, rate) in [(2, 0.02), (4, -100.0), (5, 0.03), (6, 0.06)] {
      @curvebase.Index::add_fixing(index, @time.Date::new(2024, 1, day), rate)
    }
    let stats = @statistics.SequenceStatistics::new(dimension=2)
    stats.add([0.3, 0.4])
    let analysis : &@marketmodels.HistoricalForwardRatesAnalysis = @marketmodels.HistoricalForwardRatesAnalysisImpl::new(
      stats,
      start,
      @time.Date::new(2024, 1, 6),
      @time.Period::new(1, @time.Days),
      index,
      initial_gap,
      initial_gap,
      [index],
      [],
      day_counter,
      1.0e-12,
      traits=@piecewise.Discount,
      interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
    )
    assert_eq(stats.size(), 1)
    assert_eq(stats.samples(), 2)
    @testkit.assert_close_fraction(stats.mean()[0], 0.75, 1.0e-9)
    assert_eq(analysis.skipped_dates(), [@time.Date::new(2024, 1, 3)])
    assert_true(analysis.skipped_dates_error_message()[0].contains("Missing"))
    assert_eq(analysis.failed_dates(), [@time.Date::new(2024, 1, 4)])
    assert_eq(analysis.failed_dates_error_message().length(), 1)
    assert_false(analysis.failed_dates_error_message()[0].is_empty())
    assert_eq(analysis.fixing_periods().length(), 1)
    analysis.fixing_periods()[0].add_assign(@time.Period::new(1, @time.Days))
    assert_eq(analysis.fixing_periods()[0].length(), 0)
    assert_eq(initial_gap.length(), 0)
    assert_true(@observe.Settings::current().evaluation_date() == Some(start))
    assert_false(
      @observe.Settings::current().enforces_todays_historic_fixings(),
    )
  })
}

///|
test "historical forwards bootstrap with swap fixings and replace output arrays" {
  let empty = @marketmodels.HistoricalForwardRatesAnalysisImpl::default()
  assert_true(empty.skipped_dates().is_empty())
  assert_true(empty.skipped_dates_error_message().is_empty())
  assert_true(empty.failed_dates().is_empty())
  assert_true(empty.failed_dates_error_message().is_empty())
  assert_true(empty.fixing_periods().is_empty())
  @observe.with_saved_settings(() => {
    let start = @time.Date::new(2024, 1, 1)
    @observe.Settings::set(evaluation_date=Some(start))
    let day_counter = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let tenor = @time.Period::new(1, @time.Years)
    let index = @indexes.IborIndex::new(
      "HistoricalForwardSwapFloat",
      tenor,
      0,
      Default::default(),
      calendar,
      @time.Following,
      false,
      day_counter,
    )
    let swap_index = @coupons_swaps.SwapIndexBase::new(
      "HistoricalForwardSwap",
      @time.Period::new(2, @time.Years),
      0,
      Default::default(),
      calendar,
      tenor,
      @time.Following,
      day_counter,
      index,
    )
    defer (try! @curvebase.Index::clear_fixings(swap_index))
    defer (try! @curvebase.Index::clear_fixings(index))
    for (day, rate) in [(2, 0.03), (3, 0.045)] {
      let date = @time.Date::new(2024, 1, day)
      // The first floating coupon has fixed. A flat annual curve reproduces both fixings.
      @curvebase.Index::add_fixing(index, date, rate)
      @curvebase.Index::add_fixing(swap_index, date, rate)
    }
    let skipped_dates = [start]
    let skipped_messages = ["old"]
    let failed_dates = [start]
    let failed_messages = ["old"]
    let fixing_periods = [tenor]
    let stats = @statistics.SequenceStatistics::new()
    let gap = @time.Period::new(0, @time.Days)
    @marketmodels.historicalForwardRatesAnalysis(
      stats,
      skipped_dates,
      skipped_messages,
      failed_dates,
      failed_messages,
      fixing_periods,
      start,
      @time.Date::new(2024, 1, 3),
      @time.Period::new(1, @time.Days),
      index,
      gap,
      tenor,
      [],
      [swap_index],
      day_counter,
      traits=@piecewise.Discount,
      interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
    )
    assert_true(skipped_dates.is_empty())
    assert_true(skipped_messages.is_empty())
    assert_true(failed_dates.is_empty(), msg=failed_messages.join("\n"))
    assert_true(failed_messages.is_empty())
    assert_eq(fixing_periods.length(), 2)
    assert_eq(fixing_periods[0].length(), 0)
    assert_true(fixing_periods[1] == tenor)
    assert_eq(stats.size(), 2)
    assert_eq(stats.samples(), 1)
    for mean in stats.mean() {
      @testkit.assert_close_fraction(mean, 0.5, 1.0e-9)
    }
  })
}
