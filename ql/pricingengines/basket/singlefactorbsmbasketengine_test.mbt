///|
test "average basket payoff publication and conversion" {
  let base_payoff : &@valuation.Payoff = @instruments.NullPayoff::new()
  let average : &@options.BasketPayoff = @options.AverageBasketPayoff::new(
    base_payoff,
    @linear_algebra.QlArray::from_buffer([0.5, 0.5]),
  )
  let minimum : &@options.BasketPayoff = @options.MinBasketPayoff::new(
    base_payoff,
  )
  let maximum : &@options.BasketPayoff = @options.MaxBasketPayoff::new(
    base_payoff,
  )

  let recovered = @options.as_average_basket_payoff(average).unwrap()
  assert_eq(recovered.weights()[0], 0.5)
  assert_eq(recovered.weights()[1], 0.5)
  assert_true(@options.as_average_basket_payoff(minimum) is None)
  assert_true(@options.as_average_basket_payoff(maximum) is None)
  assert_true(@options.as_basket_payoff(average) is Some(_))
}

///|
test "single-factor basket matches Black when the assets share volatility" {
  @observe.with_saved_settings(fn() raise {
    let (today, expiry) = basket_test_dates()
    @observe.Settings::set(evaluation_date=Some(today))
    let strike = 92.0
    let rate = 0.02
    let dividend = 0.01
    let discount = @math.exp(-rate)
    let forward = 90.0 * @math.exp(rate - dividend)
    let payoff = @options.AverageBasketPayoff::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, strike),
      @linear_algebra.QlArray::from_buffer([0.25, 0.75]),
    )
    let option = @options.BasketOption::new(
      payoff,
      @valuation.EuropeanExercise::new(expiry),
    )
    for volatility in [0.2, 0.0] {
      let engine = @basket.SingleFactorBsmBasketEngine::new([
        basket_test_process(120.0, rate, dividend, volatility),
        basket_test_process(80.0, rate, dividend, volatility),
      ])
      option.set_pricing_engine(engine)
      let expected = @formulas.black_formula(
        @valuation.Call,
        strike,
        forward,
        volatility,
        discount~,
      )
      let value = @valuation.Instrument::npv(option)
      assert_true((value - expected).abs() < 1.0e-10)
      if volatility > 0.0 {
        let result = @valuation.Instrument::result(option, "d")
        guard result is @valuation.AdditionalResult::Real(d)
        let expected_d = (
            @math.ln(forward / strike) - 0.5 * volatility * volatility
          ) /
          volatility
        assert_true((d - expected_d).abs() < 1.0e-12)
      }
    }
  })
}
