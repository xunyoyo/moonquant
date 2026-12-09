///|
test "forward European Heston control is exact for a time-zero reset" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let expiry = today.add_days(365)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = mc_forward_test_process(today)
    let process = @heston_hybrid.HestonProcess::new(
      market.risk_free_rate(),
      market.dividend_yield(),
      market.state_variable(),
      0.04,
      1.5,
      0.04,
      0.3,
      -0.6,
    )
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 105.0)
    let control = @vanilla_heston.AnalyticHestonEngine::new(
      @equity_models.HestonModel::new(process),
    )
    let expected = control.price_vanilla_payoff_at_date(payoff, expiry)
    let option = @options.ForwardVanillaOption::new(
      1.05,
      today,
      payoff,
      @valuation.EuropeanExercise::new(expiry),
    )
    let builder = @forward.MakeMCForwardEuropeanHestonEngine::new(process)
      .withSteps(8)
      .withSeed(42UL)
      .withAntitheticVariate()
      .withControlVariate(enabled=true)
    let engine = builder.withSamples(16).build()
    option.set_pricing_engine(engine)
    @testkit.assert_close_fraction(
      @valuation.Instrument::npv(option),
      expected,
      1.0e-13,
    )
    let continued = engine.value_with_samples(32)
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(
        engine.sample_accumulator(),
      ),
      32,
    )
    @testkit.assert_close_fraction(continued, expected, 1.0e-13)
    let direct = builder.withSamples(32).build()
    option.set_pricing_engine(direct)
    assert_eq(continued, @valuation.Instrument::npv(option))
    let unadjusted = builder.withControlVariate().withSamples(32).build()
    option.set_pricing_engine(unadjusted)
    assert_true(@valuation.Instrument::error_estimate(option) > 0.0)
  })
}
