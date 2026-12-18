// Ported from QuantLib v1.44 test-suite/basketoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Yassine Idyiahia

///|
fn gaussian_copula_test_process(
  spot : Double,
  volatility : &@equityfx.BlackVolTermStructure,
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let volatility_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(vol => {
      @observe.Observable::node(vol)
    },
  )
  volatility_handle.link_to(Some(volatility))
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.make_quote_handle(spot),
    risk_free_rate,
    risk_free_rate,
    volatility_handle,
  )
}

///|
fn basket_process_with_dividend(
  today : @time.Date,
  spot : Double,
  dividend_rate : Double,
  volatility : Double,
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let dividend_rate_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividend_rate_curve.link_to(
    Some(@yield.FlatForward::with_rate(today, dividend_rate, day_counter)),
  )
  let volatility_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  volatility_handle.link_to(
    Some(gaussian_copula_test_volatility(today, volatility)),
  )
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.make_quote_handle(spot),
    dividend_rate_curve,
    risk_free_rate,
    volatility_handle,
  )
}

///|
fn gaussian_copula_test_shared_rate(
  today : @time.Date,
  interest_rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let rate : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  rate.link_to(
    Some(@yield.FlatForward::with_rate(today, interest_rate, day_counter)),
  )
  rate
}

///|
fn gaussian_copula_test_volatility(
  today : @time.Date,
  volatility : Double,
) -> &@equityfx.BlackVolTermStructure {
  @equityfx.BlackConstantVol::new(
    today,
    @time.Calendar::new(),
    volatility,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
}

///|
test "basketoption.cpp::testGaussianCopulaSpreadEngineFlatVol" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 3, 1)
    let maturity = today.add_period(@time.Period::new(12, @time.Months))
    let exercise = @valuation.EuropeanExercise::new(maturity)
    @observe.Settings::set(evaluation_date=Some(today))
    let rate = gaussian_copula_test_shared_rate(today, 0.05)
    let process1 = gaussian_copula_test_process(
      100.0,
      gaussian_copula_test_volatility(today, 0.20),
      rate,
    )
    let process2 = gaussian_copula_test_process(
      96.0,
      gaussian_copula_test_volatility(today, 0.25),
      rate,
    )
    let engine = @basket.GaussianCopulaSpreadEngine::new(
      process1, process2, 0.5,
    )
    let call = @options.BasketOption::new(
      @options.SpreadBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, 3.0),
      ),
      exercise,
    )
    call.set_pricing_engine(engine)
    let call_value = @valuation.Instrument::npv(call)
    let put = @options.BasketOption::new(
      @options.SpreadBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Put, 3.0),
      ),
      exercise,
    )
    put.set_pricing_engine(engine)
    let put_value = @valuation.Instrument::npv(put)
    let discount = @yield.YieldTermStructure::discount(rate.get(), maturity)
    let calculated_forward = (call_value - put_value) / discount
    assert_true(((calculated_forward - 1.0) / 100.0).abs() < 1.0e-3)

    let exchange = @options.BasketOption::new(
      @options.SpreadBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, 0.0),
      ),
      exercise,
    )
    exchange.set_pricing_engine(engine)
    let copula_exchange = @valuation.Instrument::npv(exchange)
    exchange.set_pricing_engine(
      @basket.BjerksundStenslandSpreadEngine::new(process1, process2, 0.5),
    )
    let analytic_exchange = @valuation.Instrument::npv(exchange)
    assert_true((copula_exchange - analytic_exchange).abs() / 100.0 < 1.0e-3)

    let identical_asset_engine = @basket.GaussianCopulaSpreadEngine::new(
      process1,
      process1,
      1.0,
      n_points=32,
    )
    let identical_asset_exchange = @options.BasketOption::new(
      @options.SpreadBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, 0.0),
      ),
      exercise,
    )
    identical_asset_exchange.set_pricing_engine(identical_asset_engine)
    assert_true(@valuation.Instrument::npv(identical_asset_exchange) == 0.0)
  })
}

///|
test "basketoption.cpp::test2DPDEGreeks" {
  @observe.with_saved_settings(fn() raise {
    let (today, _) = basket_test_dates()
    let maturity = today.add_days(1095)
    @observe.Settings::set(evaluation_date=Some(today))
    let rate = gaussian_copula_test_shared_rate(today, 0.013)
    let spot1 = @quotes.SimpleQuote::new(Some(100.0))
    let spot2 = @quotes.SimpleQuote::new(Some(100.0))
    let volatility = gaussian_copula_test_volatility(today, 0.2)
    let process1 = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.quote_handle(spot1),
      rate,
      rate,
      @observe.Handle::new(vol => @observe.Observable::node(vol)),
    )
    let process2 = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.quote_handle(spot2),
      rate,
      rate,
      @observe.Handle::new(vol => @observe.Observable::node(vol)),
    )
    process1.black_volatility().link_to(Some(volatility))
    process2.black_volatility().link_to(Some(volatility))
    let payoff : &@options.BasketPayoff = @options.SpreadBasketPayoff::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 0.0),
    )
    let option = @options.BasketOption::new(
      payoff,
      @valuation.EuropeanExercise::new(maturity),
    )
    let pde = @basket.Fd2dBlackScholesVanillaEngine::new(
      process1, process2, 0.5,
    )
    option.set_pricing_engine(pde)
    let _ = @valuation.Instrument::npv(option)
    let calculated_greeks = pde.core.get_results().greeks
    let calculated_delta = calculated_greeks.delta.unwrap()
    let calculated_gamma = calculated_greeks.gamma.unwrap()

    let kirk = @basket.KirkEngine::new(process1, process2, 0.5)
    option.set_pricing_engine(kirk)
    let epsilon = 1.0
    let npv = @valuation.Instrument::npv(option)
    spot1.set_value(101.0)
    spot2.set_value(101.0)
    let npv_up = @valuation.Instrument::npv(option)
    spot1.set_value(99.0)
    spot2.set_value(99.0)
    let npv_down = @valuation.Instrument::npv(option)
    let expected_delta = (npv_up - npv_down) / (2.0 * epsilon)
    let expected_gamma = (npv_up + npv_down - 2.0 * npv) / (epsilon * epsilon)
    assert_true((expected_delta - calculated_delta).abs() <= 0.0005)
    assert_true((expected_gamma - calculated_gamma).abs() <= 0.0005)
  })
}

///|

///|
test "basketoption.cpp::testBjerksundStenslandSpreadEngine" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 3, 1)
    let maturity = today.add_period(@time.Period::new(12, @time.Months))
    let exercise = @valuation.EuropeanExercise::new(maturity)
    @observe.Settings::set(evaluation_date=Some(today))
    let rate = gaussian_copula_test_shared_rate(today, 0.05)
    let process1 = gaussian_copula_test_process(
      100.0,
      gaussian_copula_test_volatility(today, 0.25),
      rate,
    )
    let process2 = gaussian_copula_test_process(
      110.0,
      gaussian_copula_test_volatility(today, 0.35),
      rate,
    )
    let engine = @basket.BjerksundStenslandSpreadEngine::new(
      process1, process2, 0.75,
    )
    let call = @options.BasketOption::new(
      @options.SpreadBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, 5.0),
      ),
      exercise,
    )
    call.set_pricing_engine(engine)
    let call_value = @valuation.Instrument::npv(call)
    let put = @options.BasketOption::new(
      @options.SpreadBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Put, 5.0),
      ),
      exercise,
    )
    put.set_pricing_engine(engine)
    let put_value = @valuation.Instrument::npv(put)
    let reference_put_value = 17.850835947276213
    let tol = 100.0 * @base.QL_EPSILON
    assert_true((put_value - reference_put_value).abs() <= tol)
    let discount = @yield.YieldTermStructure::discount(rate.get(), maturity)
    let forward = (call_value - put_value) / discount
    assert_true((forward - (100.0 - 110.0 - 5.0)).abs() <= tol)
  })
}

///|
test "basketoption.cpp::testPearsonSpreadEngine" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 3, 1)
    let maturity = today.add_period(@time.Period::new(12, @time.Months))
    let exercise = @valuation.EuropeanExercise::new(maturity)
    @observe.Settings::set(evaluation_date=Some(today))
    let rate = gaussian_copula_test_shared_rate(today, 0.05)
    let process1 = gaussian_copula_test_process(
      100.0,
      gaussian_copula_test_volatility(today, 0.25),
      rate,
    )
    let process2 = gaussian_copula_test_process(
      110.0,
      gaussian_copula_test_volatility(today, 0.35),
      rate,
    )
    let engine = @basket.PearsonSpreadEngine::new(process1, process2, 0.75)
    let call = @options.BasketOption::new(
      @options.SpreadBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, 5.0),
      ),
      exercise,
    )
    call.set_pricing_engine(engine)
    let call_value = @valuation.Instrument::npv(call)
    let put = @options.BasketOption::new(
      @options.SpreadBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Put, 5.0),
      ),
      exercise,
    )
    put.set_pricing_engine(engine)
    let put_value = @valuation.Instrument::npv(put)
    let discount = @yield.YieldTermStructure::discount(rate.get(), maturity)
    let forward = (call_value - put_value) / discount
    assert_true((forward - (100.0 - 110.0 - 5.0)).abs() <= 1.0e-10)

    let exchange = @options.BasketOption::new(
      @options.SpreadBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, 0.0),
      ),
      exercise,
    )
    exchange.set_pricing_engine(engine)
    let pearson_exchange = @valuation.Instrument::npv(exchange)
    exchange.set_pricing_engine(
      @basket.BjerksundStenslandSpreadEngine::new(process1, process2, 0.75),
    )
    let bjerksund_exchange = @valuation.Instrument::npv(exchange)
    assert_true((pearson_exchange - bjerksund_exchange).abs() <= 1.0e-6)
  })
}

///|
test "basketoption.cpp::testDengLiZhouWithNegativeStrike" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 5, 27)
    let maturity = today.add_period(@time.Period::new(6, @time.Months))
    let exercise = @valuation.EuropeanExercise::new(maturity)
    @observe.Settings::set(evaluation_date=Some(today))
    let rate = gaussian_copula_test_shared_rate(today, 0.03)
    let processes = [
      basket_process_with_dividend(today, 220.0, 0.04, 0.4, rate),
      basket_process_with_dividend(today, 105.0, 0.075, 0.25, rate),
      basket_process_with_dividend(today, 45.0, 0.05, 0.3, rate),
      basket_process_with_dividend(today, 1.0e-12, 0.1, 0.25, rate),
    ]
    let correlation = @linear_algebra.Matrix::from_rows([
      [1.0, 0.8, -0.2, 0.0],
      [0.8, 1.0, 0.3, 0.3],
      [-0.2, 0.3, 1.0, 0.0],
      [0.0, 0.3, 0.0, 1.0],
    ])
    let payoff = @options.AverageBasketPayoff::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, -2.0),
      @linear_algebra.QlArray::from_buffer([0.5, -2.0, 2.0, -0.75]),
    )
    let option = @options.BasketOption::new(payoff, exercise)
    option.set_pricing_engine(
      @basket.DengLiZhouBasketEngine::new(processes, correlation),
    )
    let calculated = @valuation.Instrument::npv(option)
    assert_true((calculated - 3.34412).abs() <= 1.0e-5)
  })
}

///|
test "basketoption.cpp::testOperatorSplittingSpreadEngine" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 3, 1)
    let maturity = today.add_period(@time.Period::new(12, @time.Months))
    let exercise = @valuation.EuropeanExercise::new(maturity)
    @observe.Settings::set(evaluation_date=Some(today))
    let rate = gaussian_copula_test_shared_rate(today, 0.05)
    let discount = @yield.YieldTermStructure::discount(rate.get(), maturity)
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let dividend1 = @yield.FlatForward::with_rate(today, 0.03, day_counter)
    let dividend2 = @yield.FlatForward::with_rate(today, 0.02, day_counter)
    let forward1 = 110.0 *
      @yield.YieldTermStructure::discount(dividend1, maturity) /
      discount
    let forward2 = 90.0 *
      @yield.YieldTermStructure::discount(dividend2, maturity) /
      discount
    let process1 = gaussian_copula_test_process(
      forward1,
      gaussian_copula_test_volatility(today, 0.3),
      rate,
    )
    let process2 = gaussian_copula_test_process(
      forward2,
      gaussian_copula_test_volatility(today, 0.2),
      rate,
    )
    let option = @options.BasketOption::new(
      @options.SpreadBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, 20.0),
      ),
      exercise,
    )
    let cases = [
      (-0.9, 18.9323, 18.9361),
      (-0.7, 18.0092, 18.0120),
      (-0.5, 17.0325, 17.0344),
      (-0.4, 16.5211, 16.5227),
      (-0.3, 15.9925, 15.9937),
      (-0.2, 15.4449, 15.4458),
      (-0.1, 14.8762, 14.8768),
      (0.0, 14.2840, 14.2843),
      (0.1, 13.6651, 13.6654),
      (0.2, 13.0160, 13.0161),
      (0.3, 12.3319, 12.3319),
      (0.4, 11.6067, 11.6067),
      (0.5, 10.8323, 10.8323),
      (0.7, 9.0863, 9.0862),
      (0.9, 6.9148, 6.9134),
    ]
    for (rho, first_expected, second_expected) in cases {
      option.set_pricing_engine(
        @basket.OperatorSplittingSpreadEngine::new(
          process1,
          process2,
          rho,
          order=@basket.First,
        ),
      )
      let first_value = @valuation.Instrument::npv(option)
      assert_true((first_value - first_expected).abs() <= 0.0001)
      option.set_pricing_engine(
        @basket.OperatorSplittingSpreadEngine::new(
          process1,
          process2,
          rho,
          order=@basket.Second,
        ),
      )
      let second_value = @valuation.Instrument::npv(option)
      assert_true((second_value - second_expected).abs() <= 0.0005)
    }
  })
}

///|
test "basketoption.cpp::testNoDivByZeroOperatorSplitting" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 12, 5)
    let maturity = today.add_period(@time.Period::new(18, @time.Months))
    let exercise = @valuation.EuropeanExercise::new(maturity)
    @observe.Settings::set(evaluation_date=Some(today))
    let rate = gaussian_copula_test_shared_rate(today, 0.0)
    let payoff = @options.SpreadBasketPayoff::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Put, 50.0),
    )
    let option = @options.BasketOption::new(payoff, exercise)
    let make_engine = fn(volatility : Double) raise {
      let process1 = gaussian_copula_test_process(
        160.0,
        gaussian_copula_test_volatility(today, 0.75),
        rate,
      )
      let process2 = gaussian_copula_test_process(
        100.0,
        gaussian_copula_test_volatility(today, volatility * 1.5),
        rate,
      )
      @basket.OperatorSplittingSpreadEngine::new(
        process1,
        process2,
        1.0 / 3.0,
        order=@basket.Second,
      )
    }
    let epsilon = 1.0e-5
    option.set_pricing_engine(make_engine(0.25 - epsilon))
    let left = @valuation.Instrument::npv(option)
    option.set_pricing_engine(make_engine(0.25 + epsilon))
    let right = @valuation.Instrument::npv(option)
    let expected = 0.5 * (right + left)
    option.set_pricing_engine(make_engine(0.25))
    let calculated = @valuation.Instrument::npv(option)
    assert_true(calculated.is_finite())
    assert_true((calculated - expected).abs() <= 5.0e-8)
  })
}

///|
test "basketoption.cpp::testGoldenChoiBasketEngineExample" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 9, 26)
    let maturity = today.add_period(@time.Period::new(18, @time.Months))
    let exercise = @valuation.EuropeanExercise::new(maturity)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let rate : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    rate.link_to(Some(@yield.FlatForward::with_rate(today, 0.05, day_counter)))
    let dividend_rates = [0.075, 0.035, 0.08, 0.02]
    let volatilities = [0.45, 0.4, 0.35, 0.2]
    let spots = [100.0, 50.0, 75.0, 25.0]
    let spot_quotes = Array::makei(4, i => {
      @quotes.SimpleQuote::new(Some(spots[i]))
    })
    let processes = Array::makei(4, i => {
      let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      dividend.link_to(
        Some(
          @yield.FlatForward::with_rate(today, dividend_rates[i], day_counter),
        ),
      )
      let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      volatility.link_to(
        Some(gaussian_copula_test_volatility(today, volatilities[i])),
      )
      @equity.GeneralizedBlackScholesProcess::new(
        @quotes.quote_handle(spot_quotes[i]),
        dividend,
        rate,
        volatility,
      )
    })
    let correlation = @linear_algebra.Matrix::from_rows([
      [1.0, 0.2, 0.3, 0.0],
      [0.2, 1.0, -0.3, 0.1],
      [0.3, -0.3, 1.0, 0.7],
      [0.0, 0.1, 0.7, 1.0],
    ])
    let engine = @basket.ChoiBasketEngine::new(
      processes,
      correlation,
      lambda=7.0,
      max_nr_integration_steps=10000,
      calc_fwd_delta=true,
      control_variate=true,
    )
    let rate_discount = @yield.YieldTermStructure::discount(
      rate.get(),
      maturity,
    )
    let dividend_discounts = Array::makei(4, i => {
      @yield.YieldTermStructure::discount(
        processes[i].dividend_yield().get(),
        maturity,
      )
    })
    for
      (option_type, expected) in [
        (@valuation.Put, 15.92008513388834),
        (@valuation.Call, 22.36122704630282),
      ] {
      let option = @options.BasketOption::new(
        @options.AverageBasketPayoff::new(
          @instruments.PlainVanillaPayoff::new(option_type, 20.0),
          @linear_algebra.QlArray::from_buffer([1.0, -2.0, -1.0, 4.0]),
        ),
        exercise,
      )
      option.set_pricing_engine(engine)
      let value = @valuation.Instrument::npv(option)
      assert_true((expected - value).abs() <= 1.0e-5)
      for asset in 0..<4 {
        let base_spot = spots[asset]
        spot_quotes[asset].set_value(base_spot * 1.001)
        let up = @valuation.Instrument::npv(option)
        spot_quotes[asset].set_value(base_spot * 0.999)
        let down = @valuation.Instrument::npv(option)
        spot_quotes[asset].set_value(base_spot)
        let delta_spot = (up - down) / (0.002 * base_spot)
        let expected_delta_forward = delta_spot /
          dividend_discounts[asset] *
          rate_discount
        let result = @valuation.Instrument::result(
          option,
          "forwardDelta " + asset.to_string(),
        )
        guard result is @valuation.AdditionalResult::Real(actual_delta)
        assert_true((expected_delta_forward - actual_delta).abs() <= 5.0e-5)
      }
    }
  })
}

///|
test "basketoption.cpp::testStrangSplittingSpreadEngineVsMathematica" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 5, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let rate = gaussian_copula_test_shared_rate(today, 0.05)
    let cases = [
      (
        5, 20.0, 0.1, 0.6, 15.39520956886349, 15.39641179190707, 15.41992212706643,
      ),
      (
        10, 20.0, 0.1, 0.6, 22.91537136258191, 22.89480115264337, 22.95919510928365,
      ),
      (
        20, 20.0, 0.1, 0.6, 33.69859018569740, 33.59697949481467, 33.73582501903848,
      ),
      (
        1, 20.0, 0.3, 0.6, 10.97517111578040, 10.97662152028116, 10.97661321814579,
      ),
      (
        2, 20.0, 0.3, 0.6, 15.68896063758723, 15.69277461480688, 15.69275497617036,
      ),
      (
        3, 20.0, 0.3, 0.6, 19.33110275816226, 19.33760645637910, 19.33758123861756,
      ),
      (
        4, 20.0, 0.3, 0.6, 22.40185479100672, 22.41113452093983, 22.41111679131122,
      ),
      (
        5, 20.0, 0.3, 0.6, 25.09737848235137, 25.10937922536118, 25.10938819057636,
      ),
      (
        1, 10.0, 0.3, 0.6, 16.10447007803242, 16.10494344785443, 16.10494658134660,
      ),
      (
        1, 40.0, 0.3, 0.6, 4.657519189575983, 4.657079657030094, 4.656973008981588,
      ),
      (
        1, 60.0, 0.3, 0.6, 1.837359067901817, 1.831230481909945, 1.831241843743509,
      ),
      (
        1, 20.0, 0.5, 0.6, 18.79838447214884, 18.79674735337080, 18.79654551825391,
      ),
      (
        1, 20.0, 0.3, -0.9, 20.17112122874686, 20.14780367419582, 20.15151348149147,
      ),
      (
        1, 20.0, 0.3, 0.0, 15.38036208157481, 15.37697052349819, 15.37728179978961,
      ),
      (
        2, 20.0, 0.3, -0.5, 25.80847626931109, 25.77323435009942, 25.77810550213640,
      ),
    ]
    for
      (
        years,
        strike,
        volatility1,
        rho,
        kirk_expected,
        first_expected,
        second_expected,
      ) in cases {
      let maturity = today.add_days(years * 365)
      let exercise = @valuation.EuropeanExercise::new(maturity)
      let discount = @yield.YieldTermStructure::discount(rate.get(), maturity)
      let forward1 = 110.0 / discount
      let forward2 = 90.0 / discount
      let process1 = gaussian_copula_test_process(
        forward1,
        gaussian_copula_test_volatility(today, volatility1),
        rate,
      )
      let process2 = gaussian_copula_test_process(
        forward2,
        gaussian_copula_test_volatility(today, 0.2),
        rate,
      )
      let option = @options.BasketOption::new(
        @options.SpreadBasketPayoff::new(
          @instruments.PlainVanillaPayoff::new(@valuation.Call, strike),
        ),
        exercise,
      )
      option.set_pricing_engine(
        @basket.KirkEngine::new(process1, process2, rho),
      )
      let kirk_value = @valuation.Instrument::npv(option)
      assert_true(
        (kirk_value - kirk_expected).abs() <=
        100.0 * @base.QL_EPSILON * kirk_expected,
      )
      option.set_pricing_engine(
        @basket.OperatorSplittingSpreadEngine::new(
          process1,
          process2,
          rho,
          order=@basket.First,
        ),
      )
      let first_value = @valuation.Instrument::npv(option)
      assert_true(
        (first_value - first_expected).abs() <=
        100.0 * @base.QL_EPSILON * first_expected,
      )
      option.set_pricing_engine(
        @basket.OperatorSplittingSpreadEngine::new(
          process1,
          process2,
          rho,
          order=@basket.Second,
        ),
      )
      let second_value = @valuation.Instrument::npv(option)
      assert_true(
        (second_value - second_expected).abs() <=
        100.0 * @base.QL_EPSILON * second_expected,
      )
    }
  })
}
