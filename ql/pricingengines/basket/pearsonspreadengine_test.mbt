///|
test "Pearson spread engine prices a European call" {
  @observe.with_saved_settings(fn() raise {
    let (today, expiry) = basket_test_dates()
    @observe.Settings::set(evaluation_date=Some(today))
    let option = @options.BasketOption::new(
      @options.SpreadBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, 5.0),
      ),
      @valuation.EuropeanExercise::new(expiry),
    )
    let engine = @basket.PearsonSpreadEngine::new(
      basket_test_process(100.0, 0.02, 0.01, 0.2),
      basket_test_process(90.0, 0.02, 0.01, 0.25),
      0.25,
    )
    option.set_pricing_engine(engine)
    let value = @valuation.Instrument::npv(option)
    assert_true(value > 0.0)
    assert_true(value < 100.0)
  })
}
