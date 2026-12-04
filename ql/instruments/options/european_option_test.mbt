///|
test "settings invalidate a cached price when the option expires" {
  @observe.with_saved_settings(fn() raise {
    let expiry = @time.Date::new(2026, 12, 31)
    @observe.Settings::set(
      evaluation_date=Some(expiry.sub_days(1)),
      include_reference_date_events=false,
    )
    let engine = @valuation.PricingEngine::new(fn(
      _ : @options.EuropeanOptionArguments,
    ) {
      3.0
    })
    let option = @options.EuropeanOption::new(
      { option_type: Call, strike: 100.0, expiry, },
      engine,
    )
    assert_eq(option.npv(), 3.0)
    @observe.Settings::set(evaluation_date=Some(expiry))
    assert_eq(option.npv(), 0.0)
    assert_eq(engine.calculation_count(), 1UL)
    @observe.Settings::set(include_reference_date_events=true)
    assert_eq(option.npv(), 3.0)
    assert_eq(engine.calculation_count(), 2UL)
  })
}
