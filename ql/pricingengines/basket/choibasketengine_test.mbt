///|
test "Choi basket pricing returns value and forward deltas" {
  @observe.with_saved_settings(fn() raise {
    let (today, expiry) = basket_test_dates()
    @observe.Settings::set(evaluation_date=Some(today))
    let payoff = @options.AverageBasketPayoff::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 95.0),
      @linear_algebra.QlArray::from_buffer([0.5, 0.5]),
    )
    let option = @options.BasketOption::new(
      payoff,
      @valuation.EuropeanExercise::new(expiry),
    )
    let engine = @basket.ChoiBasketEngine::new(
      [
        basket_test_process(100.0, 0.02, 0.01, 0.2),
        basket_test_process(90.0, 0.02, 0.01, 0.25),
      ],
      @linear_algebra.Matrix::from_rows([[1.0, 0.25], [0.25, 1.0]]),
      max_nr_integration_steps=1000,
      calc_fwd_delta=true,
      control_variate=true,
    )
    option.set_pricing_engine(engine)
    let value = @valuation.Instrument::npv(option)
    assert_true(value > 0.0)
    for asset in 0..<2 {
      let result = @valuation.Instrument::result(
        option,
        "forwardDelta " + asset.to_string(),
      )
      guard result is @valuation.Real(delta)
      assert_true(delta > 0.0)
    }
  })
}
