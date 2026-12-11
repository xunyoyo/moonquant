///|
test "affine swap calculator rebuilds OIS and vanilla swaps by type" {
  @observe.with_saved_settings(fn() raise {
    let start = @time.Date::new(2025, 1, 2)
    let end = @time.Date::new(2026, 1, 2)
    @observe.Settings::set(evaluation_date=Some(start))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let schedule = @schedules.Schedule::from_dates(
      [start, end],
      calendar~,
      convention=@time.Unadjusted,
      tenor=@time.Period::new(1, @time.Years),
    )
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    curve.link_to(Some(@yield.FlatForward::with_rate(start, 0.05, day_counter)))
    let model = @onefactormodels.HullWhite::new(curve)
    let one_d : &@grid.Fdm1dMesher = @grid.Predefined1dMesher::new([0.0, 0.01])
    let composite = @grid.FdmMesherComposite::one(one_d)
    let mesher : &@grid.FdmMesher = composite
    let exercise_dates = @sorted_map.SortedMap::new()
    let end_time = day_counter.year_fraction(start, end)
    exercise_dates.set(0.0, start)
    exercise_dates.set(end_time, end)
    let overnight = @indexes.OvernightIndex::new(
      "TestON",
      0,
      @currencies.eur_currency(),
      calendar,
      day_counter,
      forwarding=curve,
    )
    let ois = @coupons_swaps.OvernightIndexedSwap::new(
      @swapbase.Payer,
      100.0,
      schedule,
      0.03,
      day_counter,
      overnight,
    )
    let ois_base : &@swapbase.FixedVsFloatingSwap = ois
    let ois_calculator = FdmAffineModelSwapInnerValue::new(
      model, model, ois_base, exercise_dates, mesher, 0,
    )
    assert_true(
      @coupons_swaps.as_overnight_indexed_swap(ois_calculator.swap) is Some(_),
    )
    let iter = composite.layout().begin()
    let calculator : &FdmInnerValueCalculator = ois_calculator
    let first = FdmInnerValueCalculator::innerValue(calculator, iter, 0.0)
    assert_true(first > 0.0)
    let original_forward = ois_calculator.fwd_ts.get()
    iter.next()
    let second = FdmInnerValueCalculator::avgInnerValue(calculator, iter, 0.0)
    assert_true(second > first)
    assert_true(physical_equal(original_forward, ois_calculator.fwd_ts.get()))
    assert_eq(
      FdmInnerValueCalculator::innerValue(calculator, iter, end_time),
      0.0,
    )
    assert_false(physical_equal(original_forward, ois_calculator.fwd_ts.get()))

    let vanilla = @coupons_swaps.VanillaSwap::new(
      @swapbase.Payer,
      100.0,
      schedule,
      0.03,
      day_counter,
      schedule,
      overnight.as_ibor_index(),
      0.0,
      day_counter,
    )
    let vanilla_base : &@swapbase.FixedVsFloatingSwap = vanilla
    let vanilla_calculator = FdmAffineModelSwapInnerValue::new(
      model, model, vanilla_base, exercise_dates, mesher, 0,
    )
    assert_true(
      @coupons_swaps.as_overnight_indexed_swap(vanilla_calculator.swap) is None,
    )
    let floating_leg = @swapbase.FixedVsFloatingSwap::floating_leg(
      vanilla_calculator.swap,
    )
    assert_true(@coupons_swaps.as_ibor_coupon(floating_leg[0]) is Some(_))
    assert_true(vanilla_calculator.innerValue(iter, 0.0) > 0.0)
  })
}
