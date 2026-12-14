///|
test "first-stage Ibor stripping recovers flat shifted-lognormal volatility" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 6)
    @observe.Settings::set(evaluation_date=Some(today))
    let (fixed_surface, ibor, _, _, quote) = stripper_market(today, today)
    let vol_handle = @quotes.quote_handle(quote)
    let surface = @capfloor_vol.CapFloorTermVolSurface::with_settlement_days_handles(
      0,
      @curvebase.TermStructure::calendar(fixed_surface),
      @time.Following,
      fixed_surface.option_tenors(),
      fixed_surface.strikes(),
      [[vol_handle, vol_handle], [vol_handle, vol_handle]],
      day_counter=@curvebase.TermStructure::day_counter(fixed_surface),
    )
    let stripper = @optionlet_stripping.OptionletStripper1::new(
      surface,
      ibor,
      accuracy=1.0e-10,
      displacement=0.01,
    )
    let source : &@optionlet_stripping.StrippedOptionletBase = stripper
    assert_true(source.as_optionlet_stripper() is Some(_))
    assert_eq(source.optionlet_maturities(), 3)
    let switch = stripper.switchStrike()
    let rates = source.atm_optionlet_rates()
    assert_eq(switch, (rates[0] + rates[1] + rates[2]) / 3.0)
    assert_true(0.01 < switch && switch < 0.04)
    let term_prices = stripper.capFloorPrices()
    let optionlet_prices = stripper.optionletPrices()
    let term_vols = stripper.capFloorVolatilities()
    let caplet_vols = stripper.capletVols()
    assert_eq(term_prices.rows(), 3)
    assert_eq(term_prices.columns(), 2)
    for i in 0..<3 {
      let vols = source.optionlet_volatilities(i)
      for j in 0..<2 {
        let previous_price = if i == 0 { 0.0 } else { term_prices[(i - 1, j)] }
        assert_eq(
          optionlet_prices[(i, j)],
          term_prices[(i, j)] - previous_price,
        )
        assert_true((term_vols[(i, j)] - 0.20).abs() < 1.0e-14)
        assert_true((vols[j] - 0.20).abs() < 1.0e-8)
        assert_eq(caplet_vols[(i, j)], 0.0)
      }
    }
    term_prices[(0, 0)] = -1.0
    assert_eq(stripper.capFloorPrices()[(0, 0)], optionlet_prices[(0, 0)])
    let adapter = @optionlet_stripping.StrippedOptionletAdapter::new(source)
    assert_true(adapter.optionlet_stripper() is Some(_))
    let time = source.optionlet_fixing_times()[2]
    assert_true(
      (@optionlet.OptionletVolatilityStructure::volatility_time(
        adapter, time, 0.04,
      ) -
      0.20).abs() <
      1.0e-8,
    )
    quote.set_value(0.23)
    assert_true((source.optionlet_volatilities(2)[1] - 0.23).abs() < 1.0e-8)
    let volatility = @optionlet.OptionletVolatilityStructure::volatility_time(
      adapter, time, 0.04,
    )
    assert_true((volatility - 0.23).abs() < 1.0e-8)
  })
}

///|
test "first-stage overnight stripping recovers flat normal volatility" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 6)
    @observe.Settings::set(evaluation_date=Some(today))
    let (surface, _, overnight, discount, quote) = stripper_market(today, today)
    quote.set_value(0.01)
    let stripper = @optionlet_stripping.OptionletStripper1::new(
      surface,
      overnight.as_ibor_index(),
      switch_strike=0.03,
      discount~,
      volatility_type=@volatility.Normal,
      optionlet_frequency=@time.Period::new(6, @time.Months),
      payment_lag=2U,
    )
    let source : &@optionlet_stripping.StrippedOptionletBase = stripper
    assert_eq(stripper.switchStrike(), 0.03)
    assert_false(@observe.LazyObjectBehavior::is_calculated(stripper))
    assert_eq(source.optionlet_maturities(), 4)
    for i in 0..<4 {
      for vol in source.optionlet_volatilities(i) {
        assert_true((vol - 0.01).abs() < 1.0e-10)
      }
    }
    assert_true(@observe.LazyObjectBehavior::is_calculated(stripper))
  })
}

///|
test "first-stage stripping reports or suppresses implied-volatility failures" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 6)
    @observe.Settings::set(evaluation_date=Some(today))
    let (surface, ibor, _, _, _) = stripper_market(today, today)
    let strict = @optionlet_stripping.OptionletStripper1::new(
      surface,
      ibor,
      max_iterations=0U,
    )
    let result = Ok(strict.capFloorPrices()) catch { error => Err(error) }
    guard result is Err(@base.QlError::Failure(message)) else {
      fail("expected a bootstrap failure")
    }
    assert_true(message.has_prefix("could not bootstrap optionlet:\n type:"))
    assert_true(message.contains("maximum number of function evaluations (0)"))
    assert_false(@observe.LazyObjectBehavior::is_calculated(strict))

    let permissive = @optionlet_stripping.OptionletStripper1::new(
      surface,
      ibor,
      max_iterations=0U,
      dont_throw=true,
    )
    let prices = permissive.capFloorPrices()
    assert_true(prices[(0, 0)] > 0.0)
    let row = @optionlet_stripping.StrippedOptionletBase::optionlet_volatilities(
      permissive, 0,
    )
    assert_eq(row[0], 0.0)
    assert_eq(row[1], 0.0)
  })
}
