///|
fn multiple_resets_test_index(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  @indexes.IborIndex::new(
    "BuilderTestIbor",
    @time.Period::new(3, @time.Months),
    2,
    @currencies.eur_currency(),
    @time.Calendar::new(implementation=Some(@calendars.WeekendsOnly::new())),
    @time.ModifiedFollowing,
    false,
    @daycounters.Actual360::new().to_day_counter(),
    forwarding?,
  )
}

///|
test "MakeMultipleResetsSwap generates backward schedules from unadjusted maturity" {
  @observe.with_saved_settings(() => {
    let start = @time.Date::new(2024, 1, 4)
    @observe.Settings::set(evaluation_date=Some(start))
    let swap = @builders.MakeMultipleResetsSwap::new(
        @time.Period::new(1, @time.Years),
        multiple_resets_test_index(),
        2,
      )
      .with_effective_date(start)
      .with_fixed_rate(0.04)
      .with_nominal(100.0)
      .receive_fixed()
      .with_floating_leg_spread(0.001)
      .with_averaging_method(@core.Simple)
      .build()
    let fixed_schedule = @swapbase.FixedVsFloatingSwap::fixed_schedule(swap)
    assert_eq(fixed_schedule.size(), 3)
    assert_eq(fixed_schedule.date(1), @time.Date::new(2024, 7, 4))
    assert_eq(fixed_schedule.end_date(), @time.Date::new(2025, 1, 6))
    let resets = swap.fullResetSchedule()
    assert_eq(resets.size(), 5)
    assert_eq(resets.date(1), @time.Date::new(2024, 4, 4))
    assert_eq(resets.end_date(), @time.Date::new(2025, 1, 6))
    assert_true(
      @swapbase.FixedVsFloatingSwap::type_(swap) == @swapbase.Receiver,
    )
    assert_eq(@swapbase.FixedVsFloatingSwap::nominal(swap), 100.0)
    assert_eq(@swapbase.FixedVsFloatingSwap::spread(swap), 0.001)
    assert_true(swap.averagingMethod() == @core.Simple)
    assert_true(@valuation.Instrument::pricing_engine(swap) is None)
  })
}

///|
test "MakeMultipleResetsSwap applies negative forward starts and rejects conflicting dates" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 7, 3)))
    let builder = @builders.MakeMultipleResetsSwap::new(
        @time.Period::new(1, @time.Years),
        multiple_resets_test_index(),
        2,
      )
      .with_forward_start(@time.Period::new(-1, @time.Months))
      .with_fixed_rate(0.04)
    let spot_swap = builder.build()
    assert_eq(
      spot_swap.fullResetSchedule().start_date(),
      @time.Date::new(2025, 6, 6),
    )
    let effective_date = @time.Date::new(2025, 7, 11)
    let result = Ok(
      builder
      .with_effective_date(effective_date)
      .with_settlement_days(0U)
      .build(),
    ) catch {
      error => Err(error)
    }
    guard result is Err(@base.Requirement(message)) else {
      fail("expected a requirement error for conflicting date settings")
    }
    assert_eq(
      message, "withEffectiveDate and withSettlementDays are mutually exclusive",
    )
  })
}

///|
test "MakeMultipleResetsSwap uses its discount engine when solving the par fixed rate" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let forwarding : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    forwarding.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.05, day_counter)),
    )
    let discounting : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    discounting.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.02, day_counter)),
    )
    let builder = @builders.MakeMultipleResetsSwap::new(
        @time.Period::new(2, @time.Years),
        multiple_resets_test_index(forwarding~),
        2,
      )
      .with_forward_start(@time.Period::new(1, @time.Months))
      .with_fixed_leg_frequency(@time.Annual)
    let default_swap = builder.build()
    let discounted_swap = builder
      .with_discounting_term_structure(discounting)
      .build()
    let default_rate = @swapbase.FixedVsFloatingSwap::fixed_rate(default_swap)
    let discounted_rate = @swapbase.FixedVsFloatingSwap::fixed_rate(
      discounted_swap,
    )
    assert_true((default_rate - discounted_rate).abs() > 1.0e-6)
    assert_true(@valuation.Instrument::npv(default_swap).abs() < 1.0e-12)
    assert_true(@valuation.Instrument::npv(discounted_swap).abs() < 1.0e-12)
    let restored_swap = builder.with_pricing_engine(None).build()
    assert_eq(
      @swapbase.FixedVsFloatingSwap::fixed_rate(restored_swap),
      default_rate,
    )
  })
}
