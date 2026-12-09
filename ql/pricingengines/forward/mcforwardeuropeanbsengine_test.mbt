///|
test "forward European BS continues the seeded simulation" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = mc_forward_test_process(today)
    let option = @options.ForwardVanillaOption::new(
      1.05,
      today.add_days(170),
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 0.0),
      @valuation.EuropeanExercise::new(today.add_days(365)),
    )
    let builder = @forward.MakeMCForwardEuropeanBSEngine::new(process)
      .withSteps(8)
      .withBrownianBridge(enabled=true)
      .withAntitheticVariate()
      .withSeed(42UL)
    let engine = builder.withSamples(32).build()
    option.set_pricing_engine(engine)
    assert_true(@valuation.Instrument::npv(option) > 0.0)
    assert_true(@valuation.Instrument::error_estimate(option) > 0.0)
    let continued = engine.value_with_samples(64)
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(
        engine.sample_accumulator(),
      ),
      64,
    )
    let direct = builder.withSamples(64).build()
    option.set_pricing_engine(direct)
    assert_eq(continued, @valuation.Instrument::npv(option))
    assert_eq(engine.error_estimate(), direct.error_estimate())
  })
}

///|
test "forward European BS enforces the RNG error-estimate policy" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = mc_forward_test_process(today)
    let builder = @forward.MakeMCForwardEuropeanBSEngine::with_policy(
      process,
      @montecarlo.SingleVariate::from_low_discrepancy(
        @randomnumbers.low_discrepancy(),
      ),
      @statistics.GeneralStatistics::new,
    ).withStepsPerYear(8)
    assert_true(
      (Ok(builder.withAbsoluteTolerance(0.01)) catch { error => Err(error) })
      is Err(
        @base.QlError::Requirement(
          "chosen random generator policy does not allow an error estimate",
        ),
      ),
    )
    let engine = builder.withSamples(32).build()
    let option = @options.ForwardVanillaOption::new(
      1.0,
      today,
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 0.0),
      @valuation.EuropeanExercise::new(today.add_days(365)),
    )
    option.set_pricing_engine(engine)
    assert_true(@valuation.Instrument::npv(option) > 0.0)
    let results = @options.ForwardVanillaOptionEngine::core(engine).get_results()
    assert_eq(results.instrument_results.error_estimate, None)
  })
}
