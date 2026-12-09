///|
test "forward performance discounts the reset-date value in units of spot" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let reset = today.add_days(180)
    let expiry = today.add_days(365)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = mc_forward_test_process(today)
    let standard = @forward.ForwardVanillaEngine::new(process, make_original_engine=shifted => {
      @analytic.AnalyticEuropeanEngine::new(shifted)
    })
    let performance = @forward.ForwardPerformanceVanillaEngine::new(process, make_original_engine=shifted => {
      @analytic.AnalyticEuropeanEngine::new(shifted)
    })
    let option = @options.ForwardVanillaOption::new(
      1.05,
      reset,
      @instruments.PlainVanillaPayoff::new(@valuation.Put, 0.0),
      @valuation.EuropeanExercise::new(expiry),
    )
    option.set_pricing_engine(standard)
    let standard_value = @valuation.Instrument::npv(option)
    let standard_results = @options.ForwardVanillaOptionEngine::core(standard).get_results()
    let risk_free = process.risk_free_rate().get()
    let scale = risk_free.discount(reset) / 100.0
    option.set_pricing_engine(performance)
    let value = @valuation.Instrument::npv(option)
    let results = @options.ForwardVanillaOptionEngine::core(performance).get_results()
    @testkit.assert_close_fraction(value, scale * standard_value, 1.0e-13)
    assert_eq(results.greeks.delta, Some(0.0))
    assert_eq(results.greeks.gamma, Some(0.0))
    @testkit.assert_close_fraction(
      results.greeks.theta.unwrap(),
      0.05 * value,
      1.0e-13,
    )
    @testkit.assert_close_fraction(
      results.greeks.vega.unwrap(),
      scale * standard_results.greeks.vega.unwrap(),
      1.0e-13,
    )
    @testkit.assert_close_fraction(
      results.greeks.rho.unwrap(),
      scale * standard_results.greeks.rho.unwrap() - 180.0 / 365.0 * value,
      1.0e-13,
    )
    @testkit.assert_close_fraction(
      results.greeks.dividend_rho.unwrap(),
      scale * standard_results.greeks.dividend_rho.unwrap() +
      180.0 / 365.0 * value,
      1.0e-13,
    )
  })
}
