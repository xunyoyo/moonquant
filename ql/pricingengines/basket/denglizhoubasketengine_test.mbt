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

///|

///|
test "basketoption.cpp::testDengLiZhouVsPDE" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 3, 25)
    let maturity = today.add_period(@time.Period::new(6, @time.Months))
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let r : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    r.link_to(Some(@yield.FlatForward::with_rate(today, 0.05, dc)))
    let make_process = (spot, q, vol) => {
      let qh : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      qh.link_to(Some(@yield.FlatForward::with_rate(today, q, dc)))
      let vh : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      vh.link_to(
        Some(
          @equityfx.BlackConstantVol::new(today, @time.Calendar::new(), vol, dc),
        ),
      )
      @equity.GeneralizedBlackScholesProcess::new(
        @quotes.make_quote_handle(spot),
        qh,
        r,
        vh,
      )
    }
    let processes = [
      make_process(50.0, 0.075, 0.2),
      make_process(11.0, 0.05, 0.6),
      make_process(55.0, 0.08, 0.4),
      make_process(200.0, 0.04, 0.3),
    ]
    let rho = @linear_algebra.Matrix::new(4, 4)
    for i in 0..<4 {
      for j in 0..<4 {
        rho[(i, j)] = @math.exp(
          -0.5 * (i.to_double() - j.to_double()).abs() -
          (if i != j { 0.02 * (i + j).to_double() } else { 0.0 }),
        )
      }
    }
    let option = @options.BasketOption::new(
      @options.AverageBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Put, 5.0),
        @linear_algebra.QlArray::from_buffer([-1.0, -5.0, -2.0, 1.0]),
      ),
      @valuation.EuropeanExercise::new(maturity),
    )
    option.set_pricing_engine(
      @basket.DengLiZhouBasketEngine::new(processes, rho),
    )
    let calculated = @valuation.Instrument::npv(option)
    assert_true((calculated - 27.606789961125873).abs() < 1.0e-8)
    option.set_pricing_engine(
      @basket.FdndimBlackScholesVanillaEngine::with_grid(
        processes,
        rho,
        20,
        t_grid=10,
      ),
    )
    let expected = @valuation.Instrument::npv(option)
    let diff = (calculated - expected).abs()
    assert_true(diff <= 0.05)
  })
}
