///|
test "swing engine prices one put exercise at maturity and returns Greeks" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = fd_engine_test_process(
      today,
      @quotes.SimpleQuote::new(Some(100.0)),
    )
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 100.0)
    let exercise = @options.SwingExercise::new([today.add_days(365)])
    let option = @options.VanillaSwingOption::new(payoff, exercise, 0, 1)
    let engine = @vanilla_pde_lattice.FdSimpleBSSwingEngine::new(process)
    option.set_pricing_engine(engine)
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      5.5735,
      atol=0.03,
      rtol=0.0,
    )
    @testkit.assert_golden(option.option.delta(), -0.3632, atol=0.01, rtol=0.0)
    @testkit.assert_golden(option.option.gamma(), 0.01876, atol=0.003, rtol=0.0)
    @testkit.assert_golden(option.option.theta(), -1.658, atol=0.1, rtol=0.0)
  })
}

///|
test "swing engine omits theta when exercise starts on the reference date" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = fd_engine_test_process(
      today,
      @quotes.SimpleQuote::new(Some(100.0)),
    )
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 100.0)
    let exercise = @options.SwingExercise::new([today, today.add_days(365)])
    let option = @options.VanillaSwingOption::new(payoff, exercise, 0, 1)
    let engine = @vanilla_pde_lattice.FdSimpleBSSwingEngine::new(process)
    option.set_pricing_engine(engine)
    assert_true(@valuation.Instrument::npv(option) > 0.0)
    let results = @options.VanillaSwingOptionEngine::core(engine).get_results()
    assert_eq(results.greeks.theta, None)
  })
}
