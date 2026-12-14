///|
test "SwapIndex tenor clone retains the Ibor index and discount handle" {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let currency = @currencies.eur_currency()
  let ibor = @indexes.IborIndex::new(
    "CloneIbor",
    @time.Period::new(6, @time.Months),
    2,
    currency,
    calendar,
    @time.ModifiedFollowing,
    false,
    dc,
  )
  let discounting : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let original_tenor = @time.Period::new(5, @time.Years)
  let tenor = @time.Period::new(19, @time.Months)
  let index : &@coupons.SwapIndex = @coupons.SwapIndexBase::new(
    "CloneSwap",
    original_tenor,
    2,
    currency,
    calendar,
    @time.Period::new(1, @time.Years),
    @time.ModifiedFollowing,
    dc,
    ibor,
    discounting~,
  )
  let cloned = index.clone_with_tenor(tenor)
  assert_true(@indexes.InterestRateIndex::tenor(index) == original_tenor)
  assert_true(@indexes.InterestRateIndex::tenor(cloned) == tenor)
  assert_true(cloned.as_overnight_indexed_swap_index() is None)
  guard cloned.iborIndex() is Some(cloned_ibor) else {
    fail("expected the original Ibor index")
  }
  assert_true(physical_equal(cloned_ibor, ibor))
  assert_true(cloned.exogenousDiscount())
  assert_true(physical_equal(cloned.discountingTermStructure(), discounting))
}

///|
test "OvernightIndexedSwapIndex tenor clone inherits the base index behavior" {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let currency = @currencies.eur_currency()
  let overnight = @indexes.OvernightIndex::new(
    "CloneOvernight", 0, currency, calendar, dc,
  )
  let original_tenor = @time.Period::new(5, @time.Years)
  let tenor = @time.Period::new(19, @time.Months)
  let index : &@coupons.SwapIndex = @coupons.OvernightIndexedSwapIndex::new(
    "CloneOvernightSwap", original_tenor, 0, currency, overnight,
  )
  let cloned = index.clone_with_tenor(tenor)
  assert_true(@indexes.InterestRateIndex::tenor(index) == original_tenor)
  assert_true(@indexes.InterestRateIndex::tenor(cloned) == tenor)
  assert_true(index.as_overnight_indexed_swap_index() is Some(_))
  // QuantLib's inherited overload returns a base SwapIndex with the same
  // overnight floating index.
  assert_true(cloned.as_overnight_indexed_swap_index() is None)
  guard cloned.iborIndex() is Some(cloned_ibor) else {
    fail("expected the original overnight index as Ibor")
  }
  assert_true(cloned_ibor.is_overnight())
  assert_true(physical_equal(cloned_ibor, overnight.as_ibor_index()))
  assert_false(cloned.exogenousDiscount())
}

///|
test "EuriborSwapIsdaFixA inherits the SwapIndex tenor clone" {
  let original_tenor = @time.Period::new(1, @time.Years)
  let requested_tenor = @time.Period::new(5, @time.Years)
  let discount : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  for discounting in [None, Some(discount)] {
    let index : &@coupons.SwapIndex = @swap.EuriborSwapIsdaFixA::new(
      original_tenor,
      discounting?,
    )
    let cloned = index.clone_with_tenor(requested_tenor)
    assert_true(@indexes.InterestRateIndex::tenor(index) == original_tenor)
    assert_true(@indexes.InterestRateIndex::tenor(cloned) == requested_tenor)
    assert_eq(
      @indexes.InterestRateIndex::family_name(cloned),
      "EuriborSwapIsdaFixA",
    )
    assert_true(cloned.fixedLegTenor() == index.fixedLegTenor())
    assert_true(cloned.fixedLegConvention() == index.fixedLegConvention())
    assert_true(
      @indexes.InterestRateIndex::day_counter(cloned).equal(
        @indexes.InterestRateIndex::day_counter(index),
      ),
    )
    guard index.iborIndex() is Some(original_ibor) &&
      cloned.iborIndex() is Some(cloned_ibor) else {
      fail("expected the original Euribor index")
    }
    assert_true(physical_equal(original_ibor, cloned_ibor))
    assert_eq(cloned.exogenousDiscount(), discounting is Some(_))
    if discounting is Some(handle) {
      assert_true(physical_equal(cloned.discountingTermStructure(), handle))
    }
  }
}

///|
test "Gaussian swaption volatility uses date and time smile paths" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    let friday = @time.Date::new(2026, 1, 2)
    let saturday = @time.Date::new(2026, 1, 3)
    let monday = @time.Date::new(2026, 1, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let surface_calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let fixing_calendar = @time.Calendar::new(
      implementation=Some(@calendars.WeekendsOnly::new()),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let (model, ibor) = gaussian_smile_inputs(today, fixing_calendar, dc)
    let index : &@coupons.SwapIndex = @coupons.SwapIndexBase::new(
      "VolSwap",
      @time.Period::new(5, @time.Years),
      0,
      @currencies.eur_currency(),
      fixing_calendar,
      @time.Period::new(1, @time.Years),
      @time.ModifiedFollowing,
      dc,
      ibor,
    )
    let engine = @swaption_gaussian1d.Gaussian1dSwaptionEngine::new(
      model,
      integration_points=16,
      std_devs=3.0,
      extrapolate_payoff=false,
    )
    let surface = @swaption_gaussian.Gaussian1dSwaptionVolatility::new(
      surface_calendar,
      @time.Unadjusted,
      index,
      model,
      dc,
      swaption_engine=engine,
    )
    let structure : &@swaption.SwaptionVolatilityStructure = surface
    assert_eq(@curvebase.TermStructure::reference_date(structure), today)
    assert_eq(surface.max_date(), @time.Date::max_date())
    assert_eq(surface.min_strike(), 0.0)
    assert_eq(surface.max_strike(), @base.QL_MAX_REAL)
    assert_true(surface.max_swap_tenor() == @time.Period::new(100, @time.Years))
    assert_eq(structure.max_swap_length(), 100.0)
    let tenor = @time.Period::new(19, @time.Months)
    let expected_index = index.clone_with_tenor(tenor)
    for (input_date, fixing_date) in [(friday, friday), (saturday, monday)] {
      let expected : &@volatility.SmileSection = @swaption_gaussian.Gaussian1dSmileSection::new_with_swap_index(
        fixing_date,
        expected_index,
        model,
        dc,
        swaption_engine=engine,
      )
      let option_time = dc.year_fraction(today, input_date) + 0.75 / 365.0
      let swap_length = 18.75 / 12.0
      let date_smile = structure.smile_section_date_tenor(fixing_date, tenor)
      let time_smile = structure.smile_section_time_length(
        option_time, swap_length,
      )
      assert_eq(date_smile.exercise_date(), Some(fixing_date))
      assert_eq(time_smile.exercise_date(), Some(fixing_date))
      let atm = expected.atm_level()
      assert_eq(date_smile.atm_level(), atm)
      assert_eq(time_smile.atm_level(), atm)
      let expected_vol = expected.volatility(atm)
      assert_true(expected_vol > 0.0)
      assert_eq(
        structure.volatility_date_tenor(fixing_date, tenor, atm),
        expected_vol,
      )
      assert_eq(
        structure.volatility_time_length(option_time, swap_length, atm),
        expected_vol,
      )
    }
  })
}
