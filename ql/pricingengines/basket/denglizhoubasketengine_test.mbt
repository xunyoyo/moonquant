///|
test "Deng–Li–Zhou accepts average and spread payoffs for a deterministic short leg" {
  @observe.with_saved_settings(fn() raise {
    let (today, expiry) = basket_test_dates()
    @observe.Settings::set(evaluation_date=Some(today))
    let rate = 0.02
    let discount = @math.exp(-rate)
    let engine = @basket.DengLiZhouBasketEngine::new(
      [
        basket_test_process(100.0, rate, 0.0, 0.2),
        basket_test_process(90.0, rate, rate, 0.0),
      ],
      @linear_algebra.Matrix::from_rows([[1.0, 0.0], [0.0, 1.0]]),
    )
    for option_type in [@valuation.Call, @valuation.Put] {
      let payoff = @instruments.PlainVanillaPayoff::new(option_type, 10.0)
      let spread : &@options.BasketPayoff = @options.SpreadBasketPayoff::new(
        payoff,
      )
      let average : &@options.BasketPayoff = @options.AverageBasketPayoff::new(
        payoff,
        @linear_algebra.QlArray::from_buffer([1.0, -1.0]),
      )
      let expected = @formulas.black_formula(
        option_type,
        100.0,
        100.0 / discount,
        0.2,
        discount~,
      )
      for basket in [spread, average] {
        let option = @options.BasketOption::new(
          basket,
          @valuation.EuropeanExercise::new(expiry),
        )
        option.set_pricing_engine(engine)
        let value = @valuation.Instrument::npv(option)
        assert_true((value - expected).abs() < 1.0e-10)
      }
    }
  })
}

///|
test "analytic basket engines reject minimum and maximum payoffs" {
  @observe.with_saved_settings(fn() raise {
    let (today, expiry) = basket_test_dates()
    @observe.Settings::set(evaluation_date=Some(today))
    let processes = [
      basket_test_process(100.0, 0.0, 0.0, 0.2),
      basket_test_process(90.0, 0.0, 0.0, 0.2),
    ]
    let single = @basket.SingleFactorBsmBasketEngine::new(processes)
    let deng = @basket.DengLiZhouBasketEngine::new(
      processes,
      @linear_algebra.Matrix::from_rows([[1.0, 0.2], [0.2, 1.0]]),
    )
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 10.0)
    let minimum : &@options.BasketPayoff = @options.MinBasketPayoff::new(payoff)
    let maximum : &@options.BasketPayoff = @options.MaxBasketPayoff::new(payoff)
    for basket in [minimum, maximum] {
      let option = @options.BasketOption::new(
        basket,
        @valuation.EuropeanExercise::new(expiry),
      )
      option.set_pricing_engine(single)
      let single_result = Ok(@valuation.Instrument::npv(option)) catch {
        err => Err(err)
      }
      assert_true(
        single_result
        is Err(@base.QlError::Requirement("average basket payoff expected")),
      )
      option.set_pricing_engine(deng)
      let deng_result = Ok(@valuation.Instrument::npv(option)) catch {
        err => Err(err)
      }
      assert_true(
        deng_result
        is Err(
          @base.QlError::Requirement("average or spread basket payoff expected"),
        ),
      )
    }
  })
}
