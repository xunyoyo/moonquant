// Ported from QuantLib v1.44 test-suite/basketoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Yassine Idyiahia

///|
#derive(Eq)
enum BasketOptionKind {
  MinBasket
  MaxBasket
  SpreadBasket
}

///|
test "basketoption.cpp::testEuroTwoValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 7, 3)
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let cases = [
      (
        MinBasket,
        @valuation.Call,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.90,
        10.898,
        1.0e-3,
      ),
      (
        MinBasket,
        @valuation.Call,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.70,
        8.483,
        1.0e-3,
      ),
      (
        MinBasket,
        @valuation.Call,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.50,
        6.844,
        1.0e-3,
      ),
      (
        MinBasket,
        @valuation.Call,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.30,
        5.531,
        1.0e-3,
      ),
      (
        MinBasket,
        @valuation.Call,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.10,
        4.413,
        1.0e-3,
      ),
      (
        MinBasket,
        @valuation.Call,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.50,
        0.70,
        0.00,
        4.981,
        1.0e-3,
      ),
      (
        MinBasket,
        @valuation.Call,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.50,
        0.30,
        0.00,
        4.159,
        1.0e-3,
      ),
      (
        MinBasket,
        @valuation.Call,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.50,
        0.10,
        0.00,
        2.597,
        1.0e-3,
      ),
      (
        MinBasket,
        @valuation.Call,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.50,
        0.10,
        0.50,
        4.030,
        1.0e-3,
      ),
      (
        MaxBasket,
        @valuation.Call,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.90,
        17.565,
        1.0e-3,
      ),
      (
        MaxBasket,
        @valuation.Call,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.70,
        19.980,
        1.0e-3,
      ),
      (
        MaxBasket,
        @valuation.Call,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.50,
        21.619,
        1.0e-3,
      ),
      (
        MaxBasket,
        @valuation.Call,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.30,
        22.932,
        1.0e-3,
      ),
      (
        MaxBasket,
        @valuation.Call,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.10,
        24.049,
        1.1e-3,
      ),
      (
        MaxBasket,
        @valuation.Call,
        100.0,
        80.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.30,
        16.508,
        1.0e-3,
      ),
      (
        MaxBasket,
        @valuation.Call,
        100.0,
        80.0,
        80.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.30,
        8.049,
        1.0e-3,
      ),
      (
        MaxBasket,
        @valuation.Call,
        100.0,
        80.0,
        120.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.30,
        30.141,
        1.0e-3,
      ),
      (
        MaxBasket,
        @valuation.Call,
        100.0,
        120.0,
        120.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.30,
        42.889,
        1.0e-3,
      ),
      (
        MinBasket,
        @valuation.Put,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.90,
        11.369,
        1.0e-3,
      ),
      (
        MinBasket,
        @valuation.Put,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.70,
        12.856,
        1.0e-3,
      ),
      (
        MinBasket,
        @valuation.Put,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.50,
        13.890,
        1.0e-3,
      ),
      (
        MinBasket,
        @valuation.Put,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.30,
        14.741,
        1.0e-3,
      ),
      (
        MinBasket,
        @valuation.Put,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.10,
        15.485,
        1.0e-3,
      ),
      (
        MinBasket,
        @valuation.Put,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        0.50,
        0.30,
        0.30,
        0.10,
        11.893,
        1.0e-3,
      ),
      (
        MinBasket,
        @valuation.Put,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        0.25,
        0.30,
        0.30,
        0.10,
        8.881,
        1.0e-3,
      ),
      (
        MinBasket,
        @valuation.Put,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        2.00,
        0.30,
        0.30,
        0.10,
        19.268,
        1.0e-3,
      ),
      (
        MaxBasket,
        @valuation.Put,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.90,
        7.339,
        1.0e-3,
      ),
      (
        MaxBasket,
        @valuation.Put,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.70,
        5.853,
        1.0e-3,
      ),
      (
        MaxBasket,
        @valuation.Put,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.50,
        4.818,
        1.0e-3,
      ),
      (
        MaxBasket,
        @valuation.Put,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.30,
        3.967,
        1.1e-3,
      ),
      (
        MaxBasket,
        @valuation.Put,
        100.0,
        100.0,
        100.0,
        0.00,
        0.00,
        0.05,
        1.00,
        0.30,
        0.30,
        0.10,
        3.223,
        1.0e-3,
      ),
      (
        MinBasket,
        @valuation.Call,
        98.0,
        100.0,
        105.0,
        0.00,
        0.00,
        0.05,
        0.50,
        0.11,
        0.16,
        0.63,
        4.8177,
        1.0e-4,
      ),
      (
        MaxBasket,
        @valuation.Call,
        98.0,
        100.0,
        105.0,
        0.00,
        0.00,
        0.05,
        0.50,
        0.11,
        0.16,
        0.63,
        11.6323,
        1.0e-4,
      ),
      (
        MinBasket,
        @valuation.Put,
        98.0,
        100.0,
        105.0,
        0.00,
        0.00,
        0.05,
        0.50,
        0.11,
        0.16,
        0.63,
        2.0376,
        1.0e-4,
      ),
      (
        MaxBasket,
        @valuation.Put,
        98.0,
        100.0,
        105.0,
        0.00,
        0.00,
        0.05,
        0.50,
        0.11,
        0.16,
        0.63,
        0.5731,
        1.0e-4,
      ),
      (
        MinBasket,
        @valuation.Call,
        98.0,
        100.0,
        105.0,
        0.06,
        0.09,
        0.05,
        0.50,
        0.11,
        0.16,
        0.63,
        2.9340,
        1.0e-4,
      ),
      (
        MinBasket,
        @valuation.Put,
        98.0,
        100.0,
        105.0,
        0.06,
        0.09,
        0.05,
        0.50,
        0.11,
        0.16,
        0.63,
        3.5224,
        1.0e-4,
      ),
      (
        MaxBasket,
        @valuation.Call,
        98.0,
        100.0,
        105.0,
        0.06,
        0.09,
        0.05,
        0.50,
        0.11,
        0.16,
        0.63,
        8.0701,
        1.0e-4,
      ),
      (
        MaxBasket,
        @valuation.Put,
        98.0,
        100.0,
        105.0,
        0.06,
        0.09,
        0.05,
        0.50,
        0.11,
        0.16,
        0.63,
        1.2181,
        1.0e-4,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.1,
        0.20,
        0.20,
        -0.5,
        4.7530,
        1.0e-3,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.1,
        0.20,
        0.20,
        0.0,
        3.7970,
        1.0e-3,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.1,
        0.20,
        0.20,
        0.5,
        2.5537,
        1.0e-3,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.1,
        0.25,
        0.20,
        -0.5,
        5.4275,
        1.0e-3,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.1,
        0.25,
        0.20,
        0.0,
        4.3712,
        1.0e-3,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.1,
        0.25,
        0.20,
        0.5,
        3.0086,
        1.0e-3,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.1,
        0.20,
        0.25,
        -0.5,
        5.4061,
        1.0e-3,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.1,
        0.20,
        0.25,
        0.0,
        4.3451,
        1.0e-3,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.1,
        0.20,
        0.25,
        0.5,
        2.9723,
        1.0e-3,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.5,
        0.20,
        0.20,
        -0.5,
        10.7517,
        1.0e-3,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.5,
        0.20,
        0.20,
        0.0,
        8.7020,
        1.0e-3,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.5,
        0.20,
        0.20,
        0.5,
        6.0257,
        1.0e-3,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.5,
        0.25,
        0.20,
        -0.5,
        12.1941,
        1.0e-3,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.5,
        0.25,
        0.20,
        0.0,
        9.9340,
        1.0e-3,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.5,
        0.25,
        0.20,
        0.5,
        7.0067,
        1.0e-3,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.5,
        0.20,
        0.25,
        -0.5,
        12.1483,
        1.0e-3,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.5,
        0.20,
        0.25,
        0.0,
        9.8780,
        1.0e-3,
      ),
      (
        SpreadBasket,
        @valuation.Call,
        3.0,
        122.0,
        120.0,
        0.0,
        0.0,
        0.10,
        0.5,
        0.20,
        0.25,
        0.5,
        6.9284,
        1.0e-3,
      ),
    ]
    for
      (
        basket_kind,
        option_type,
        strike,
        spot1,
        spot2,
        dividend1,
        dividend2,
        rate,
        years,
        volatility1,
        volatility2,
        correlation,
        expected,
        tolerance,
      ) in cases {
      let maturity = today.add_days((years * 360.0).to_int())
      let rate_curve = @yield.FlatForward::with_rate(today, rate, day_counter)
      let rate_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      rate_handle.link_to(Some(rate_curve))
      let volatility1_curve = @equityfx.BlackConstantVol::new(
        today,
        @time.Calendar::new(),
        volatility1,
        day_counter,
      )
      let volatility2_curve = @equityfx.BlackConstantVol::new(
        today,
        @time.Calendar::new(),
        volatility2,
        day_counter,
      )
      let volatility1_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      let volatility2_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      volatility1_handle.link_to(Some(volatility1_curve))
      volatility2_handle.link_to(Some(volatility2_curve))
      let dividend1_curve = @yield.FlatForward::with_rate(
        today,
        if basket_kind == SpreadBasket {
          rate
        } else {
          dividend1
        },
        day_counter,
      )
      let dividend2_curve = @yield.FlatForward::with_rate(
        today,
        if basket_kind == SpreadBasket {
          rate
        } else {
          dividend2
        },
        day_counter,
      )
      let dividend1_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      let dividend2_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      dividend1_handle.link_to(Some(dividend1_curve))
      dividend2_handle.link_to(Some(dividend2_curve))
      let process1 = @equity.GeneralizedBlackScholesProcess::new(
        @quotes.make_quote_handle(spot1),
        dividend1_handle,
        rate_handle,
        volatility1_handle,
      )
      let process2 = @equity.GeneralizedBlackScholesProcess::new(
        @quotes.make_quote_handle(spot2),
        dividend2_handle,
        rate_handle,
        volatility2_handle,
      )
      let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
      let basket_payoff : &@options.BasketPayoff = match basket_kind {
        MinBasket => {
          let result : &@options.BasketPayoff = @options.MinBasketPayoff::new(
            payoff,
          )
          result
        }
        MaxBasket => {
          let result : &@options.BasketPayoff = @options.MaxBasketPayoff::new(
            payoff,
          )
          result
        }
        SpreadBasket => {
          let result : &@options.BasketPayoff = @options.SpreadBasketPayoff::new(
            payoff,
          )
          result
        }
      }
      let option = @options.BasketOption::new(
        basket_payoff,
        @valuation.EuropeanExercise::new(maturity),
      )
      let analytic_price = match basket_kind {
        SpreadBasket => {
          option.set_pricing_engine(
            @basket.KirkEngine::new(process1, process2, correlation),
          )
          @valuation.Instrument::npv(option)
        }
        MinBasket | MaxBasket => {
          option.set_pricing_engine(
            @basket.StulzEngine::new(process1, process2, correlation),
          )
          @valuation.Instrument::npv(option)
        }
      }
      assert_true((analytic_price - expected).abs() <= tolerance)

      let correlation_matrix = @linear_algebra.Matrix::from_rows([
        [1.0, correlation],
        [correlation, 1.0],
      ])
      let process_array = @multi.StochasticProcessArray::new(
        [process1, process2],
        correlation_matrix,
      )
      let fd_engine = @basket.Fd2dBlackScholesVanillaEngine::new(
        process1,
        process2,
        correlation,
        x_grid=50,
        y_grid=50,
        t_grid=15,
      )
      option.set_pricing_engine(fd_engine)
      let fd_price = @valuation.Instrument::npv(option)
      assert_true((fd_price - expected).abs() / expected <= 0.01)

      let mc_engine = @basket.MakeMCEuropeanBasketEngine::new(process_array)
        .withStepsPerYear(1)
        .withSamples(10000)
        .withSeed(42)
        .build()
      option.set_pricing_engine(mc_engine)
      let mc_price = @valuation.Instrument::npv(option)
      assert_true((mc_price - expected).abs() / spot1 <= 0.01)
    }
  })
}

///|
test "basketoption.cpp::testSingleFactorBsmBasketEngine" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 7, 3)
    let maturity = today.add_period(@time.Period::new(18, @time.Months))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let delta_t = day_counter.year_fraction(today, maturity)
    @observe.Settings::set(evaluation_date=Some(today))
    let cases = [
      (
        [200.0, 50.0, -125.0],
        [0.4, 0.3, -0.5],
        [0.03, 0.075, 0.04],
        0.05,
        [0.5, 0.25, 1.0],
        @valuation.Call,
      ),
      (
        [200.0, 50.0, -125.0],
        [0.4, 0.3, -0.5],
        [0.03, 0.075, 0.04],
        0.05,
        [0.5, 0.25, 1.0],
        @valuation.Put,
      ),
      (
        [100.0, 50.0],
        [0.4, -0.3],
        [0.03, 0.075],
        0.025,
        [1.0, -2.0],
        @valuation.Put,
      ),
      (
        [100.0, 50.0],
        [0.4, -0.3],
        [0.03, 0.075],
        0.025,
        [1.0, -2.0],
        @valuation.Call,
      ),
      ([100.0], [0.4], [0.03], 0.045, [1.0], @valuation.Call),
      (
        [100.0, 50.0, 100.0, 150.0],
        [0.4, 0.0, 0.2, 0.1],
        [0.03, 0.05, 0.02, 0.0],
        0.045,
        [1.0, 2.0, 1.0, 1.0],
        @valuation.Call,
      ),
      (
        [100.0, 50.0],
        [0.0, 0.0],
        [0.03, 0.05],
        0.055,
        [1.0, 1.95],
        @valuation.Call,
      ),
    ]
    for
      (spots, volatilities, dividend_rates, rate_value, weights, option_type) in cases {
      let rate_curve = @yield.FlatForward::with_rate(
        today, rate_value, day_counter,
      )
      let rate_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      rate_handle.link_to(Some(rate_curve))
      let processes = Array::makei(spots.length(), index => {
        let dividend = @yield.FlatForward::with_rate(
          today,
          dividend_rates[index],
          day_counter,
        )
        let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
            @observe.Observable::node(curve)
          },
        )
        dividend_handle.link_to(Some(dividend))
        let volatility_curve = @equityfx.BlackConstantVol::new(
          today,
          @time.Calendar::new(),
          volatilities[index],
          day_counter,
        )
        let volatility_handle : @observe.Handle[
          &@equityfx.BlackVolTermStructure,
        ] = @observe.Handle::new(curve => @observe.Observable::node(curve))
        volatility_handle.link_to(Some(volatility_curve))
        @equity.GeneralizedBlackScholesProcess::new(
          @quotes.make_quote_handle(spots[index]),
          dividend_handle,
          rate_handle,
          volatility_handle,
        )
      })
      let mut strike = 0.0
      for index in 0..<spots.length() {
        strike += weights[index] * spots[index]
      }
      let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
      let basket_payoff = @options.AverageBasketPayoff::new(
        payoff,
        @linear_algebra.QlArray::from_iter(weights.iter()),
      )
      let option = @options.BasketOption::new(
        basket_payoff,
        @valuation.EuropeanExercise::new(maturity),
      )
      option.set_pricing_engine(
        @basket.SingleFactorBsmBasketEngine::new(processes),
      )
      let calculated = @valuation.Instrument::npv(option)
      let discount = @yield.YieldTermStructure::discount(rate_curve, maturity)
      let forwards = Array::makei(spots.length(), index => {
        let dividend_discount = @yield.YieldTermStructure::discount(
          processes[index].dividend_yield().get(),
          maturity,
        )
        weights[index] *
        spots[index] *
        dividend_discount /
        discount *
        @math.exp(-0.5 * volatilities[index] * volatilities[index] * delta_t)
      })
      let sobol = @randomnumbers.SobolRsg::new(1)
      let inverse_normal = @distributions.InverseCumulativeNormal::new()
      let stats = @statistics.IncrementalStatistics::new()
      for _ in 0..<10000 {
        let z = delta_t.sqrt() *
          inverse_normal.evaluate(sobol.nextSequence().value[0])
        let mut basket_value = 0.0
        for index in 0..<spots.length() {
          basket_value += forwards[index] * @math.exp(volatilities[index] * z)
        }
        stats.add(discount * @valuation.Payoff::evaluate(payoff, basket_value))
      }
      let expected = stats.mean()
      let difference = (expected - calculated).abs()
      let tolerance = 1.0e-10.max(0.1 * stats.error_estimate())
      assert_true(difference <= tolerance)
    }
  })
}

///|
test "basketoption.cpp::testRootOfSumExponentials" {
  let invalid_roots = [
    @basket.SumExponentialsRootSolver::new(
      @linear_algebra.QlArray::from_buffer([2.0, 3.0, 4.0]),
      @linear_algebra.QlArray::from_buffer([0.2, 0.4, -0.1]),
      0.0,
    ),
    @basket.SumExponentialsRootSolver::new(
      @linear_algebra.QlArray::from_buffer([2.0, -3.0, 4.0]),
      @linear_algebra.QlArray::from_buffer([0.2, -0.4, -0.1]),
      0.0,
    ),
  ]
  for invalid_root in invalid_roots {
    let result = Ok(invalid_root.get_root()) catch { error => Err(error) }
    assert_true(result is Err(_))
  }

  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=42UL)
  let tolerance = 1.0e8 * @base.QL_EPSILON
  let accuracy = 1.0e-4 * tolerance
  for
    strategy in [
      @basket.Strategy::Brent,
      @basket.Strategy::Newton,
      @basket.Strategy::Ridder,
      @basket.Strategy::Halley,
    ] {
    let statistics = @statistics.IncrementalStatistics::new()
    let mut function_evaluations = 0
    for _ in 0..<10000 {
      let size = (rng.nextInt32() % 10 + 1).to_int()
      let offset = if rng.nextReal() < 0.3 { -1.0 } else { 0.0 }
      let coefficients = Array::makei(size, _ => rng.nextReal() + offset)
      let exponents = Array::makei(size, index => {
        let sign = if coefficients[index] >= 0.0 { 1.0 } else { -1.0 }
        sign * rng.nextReal()
      })
      let coefficient_array = @linear_algebra.QlArray::from_iter(
        coefficients.iter(),
      )
      let exponent_array = @linear_algebra.QlArray::from_iter(exponents.iter())
      let low_solver = @basket.SumExponentialsRootSolver::new(
        coefficient_array, exponent_array, 0.0,
      )
      let min_value = low_solver.call(-10.0)
      let high_solver = @basket.SumExponentialsRootSolver::new(
        coefficient_array, exponent_array, 0.0,
      )
      let max_value = high_solver.call(10.0)
      let strike = (max_value - min_value) * rng.nextReal() + min_value
      let reference = @basket.SumExponentialsRootSolver::new(
        coefficient_array, exponent_array, strike,
      ).get_root(x_tol=accuracy, strategy=@basket.Strategy::Brent)
      let solver = @basket.SumExponentialsRootSolver::new(
        coefficient_array, exponent_array, strike,
      )
      let root = solver.get_root(x_tol=tolerance, strategy~)
      statistics.add(reference - root)
      function_evaluations += solver.get_f_ctr() +
        solver.get_derivative_ctr() +
        solver.get_second_derivative_ctr()
    }
    assert_true(function_evaluations <= 15 * 10000)
    assert_true(statistics.standard_deviation() <= 10.0 * tolerance)
  }
}

///|
test "basketoption.cpp::testOddSamples" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 7, 3)
    let maturity = today.add_days(180)
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let rate_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    rate_handle.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.06, day_counter)),
    )
    let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    dividend_handle.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.0, day_counter)),
    )
    let volatility_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    volatility_handle.link_to(
      Some(
        @equityfx.BlackConstantVol::new(
          today,
          @time.Calendar::new(),
          0.4,
          day_counter,
        ),
      ),
    )
    let process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.make_quote_handle(80.0),
      dividend_handle,
      rate_handle,
      volatility_handle,
    )
    let process_array = @multi.StochasticProcessArray::new(
      [process],
      @linear_algebra.Matrix::from_rows([[1.0]]),
    )
    let engine = @basket.MakeMCAmericanBasketEngine::new(process_array)
      .withSteps(53)
      .withAntitheticVariate()
      .withSamples(10001)
      .withCalibrationSamples(2500)
      .withSeed(0)
      .build()
    let option = @options.BasketOption::new(
      @options.MaxBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Put, 100.0),
      ),
      @valuation.AmericanExercise::new(today, maturity),
    )
    option.set_pricing_engine(engine)
    let calculated = @valuation.Instrument::npv(option)
    assert_true((calculated - 21.6059).abs() / 80.0 <= 1.0e-2)
  })
}

///|
test "basketoption.cpp::testTavellaValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 7, 3)
    let maturity = today.add_days(1080)
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let rate_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    rate_handle.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.05, day_counter)),
    )
    let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    dividend_handle.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.1, day_counter)),
    )
    let processes : Array[&@processes.StochasticProcess1D] = Array::makei(3, index => {
      let volatility_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      volatility_handle.link_to(
        Some(
          @equityfx.BlackConstantVol::new(
            today,
            @time.Calendar::new(),
            0.2,
            day_counter,
          ),
        ),
      )
      @equity.GeneralizedBlackScholesProcess::new(
        @quotes.make_quote_handle(100.0),
        dividend_handle,
        rate_handle,
        volatility_handle,
      )
    })
    let correlation = @linear_algebra.Matrix::from_rows([
      [1.0, -0.25, 0.25],
      [-0.25, 1.0, 0.3],
      [0.25, 0.3, 1.0],
    ])
    let process = @multi.StochasticProcessArray::new(processes, correlation)
    let engine = @basket.MakeMCAmericanBasketEngine::new(process)
      .withSteps(20)
      .withAntitheticVariate()
      .withSamples(10000)
      .withCalibrationSamples(2500)
      .withSeed(0)
      .build()
    let option = @options.BasketOption::new(
      @options.MaxBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      ),
      @valuation.AmericanExercise::new(today, maturity),
    )
    option.set_pricing_engine(engine)
    let calculated = @valuation.Instrument::npv(option)
    assert_true((calculated - 18.082).abs() / 100.0 <= 0.01)
  })
}

///|
test "basketoption.cpp::testNdimPDEinDifferentDims" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 2, 25)
    let maturity = today.add_period(@time.Period::new(6, @time.Months))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let rate : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.05, day_counter,
    )
    let rate_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    rate_handle.link_to(Some(rate))
    let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    dividend_handle.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.0, day_counter)),
    )
    let spots = [100.0, 50.0, 75.0, 120.0]
    let volatilities = [0.3, 0.2, 0.6, 0.4]
    let processes : Array[@equity.GeneralizedBlackScholesProcess] = []
    let mut strike = 5.0
    for dimensions in 1..<=4 {
      let index = dimensions - 1
      let volatility_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      volatility_handle.link_to(
        Some(
          @equityfx.BlackConstantVol::new(
            today,
            @time.Calendar::new(),
            volatilities[index],
            day_counter,
          ),
        ),
      )
      processes.push(
        @equity.GeneralizedBlackScholesProcess::new(
          @quotes.make_quote_handle(spots[index]),
          dividend_handle,
          rate_handle,
          volatility_handle,
        ),
      )
      strike += spots[index]
      let correlation = @linear_algebra.Matrix::from_rows(
        Array::makei(dimensions, i => {
          Array::makei(dimensions, j => {
            @math.exp(-0.5 * (i - j).abs().to_double())
          })
        }),
      )
      let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, strike)
      let basket_payoff = @options.AverageBasketPayoff::new(
        payoff,
        @linear_algebra.QlArray::from_iter(Array::make(dimensions, 1.0).iter()),
      )
      let exercise = @valuation.EuropeanExercise::new(maturity)
      let option = @options.BasketOption::new(basket_payoff, exercise)
      if dimensions == 1 {
        option.set_pricing_engine(
          @basket.SingleFactorBsmBasketEngine::new(processes),
        )
      } else {
        option.set_pricing_engine(
          @basket.ChoiBasketEngine::new(processes, correlation, lambda=15.0),
        )
      }
      let expected = @valuation.Instrument::npv(option)
      option.set_pricing_engine(
        @basket.FdndimBlackScholesVanillaEngine::new(
          processes,
          correlation,
          Array::make(dimensions, 30),
          t_grid=7,
        ),
      )
      let calculated = @valuation.Instrument::npv(option)
      assert_true((calculated - expected).abs() <= 0.05)
    }
  })
}

///|
test "basketoption.cpp::testNdimPDEvs2dimPDE" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 2, 25)
    let maturity = today.add_period(@time.Period::new(6, @time.Months))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let rate_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    rate_handle.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.1, day_counter)),
    )
    let zero_dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    zero_dividend_handle.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.0, day_counter)),
    )
    let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    dividend_handle.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.075, day_counter)),
    )
    let vol1_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    vol1_handle.link_to(
      Some(
        @equityfx.BlackConstantVol::new(
          today,
          @time.Calendar::new(),
          0.5,
          day_counter,
        ),
      ),
    )
    let vol2_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    vol2_handle.link_to(
      Some(
        @equityfx.BlackConstantVol::new(
          today,
          @time.Calendar::new(),
          0.3,
          day_counter,
        ),
      ),
    )
    let p1 = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.make_quote_handle(110.0),
      zero_dividend_handle,
      rate_handle,
      vol1_handle,
    )
    let p2 = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.make_quote_handle(100.0),
      dividend_handle,
      rate_handle,
      vol2_handle,
    )
    let processes = [p1, p2]
    let rho = 0.75
    let correlation = @linear_algebra.Matrix::from_rows([[1.0, rho], [rho, 1.0]])
    let two_dim_engine = @basket.Fd2dBlackScholesVanillaEngine::new(
      p1,
      p2,
      rho,
      x_grid=25,
      y_grid=25,
      t_grid=100,
    )
    let n_dim_engine = @basket.FdndimBlackScholesVanillaEngine::new(
      processes,
      correlation,
      [25, 25],
      t_grid=100,
    )
    let european_exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      maturity,
    )
    let american_exercise : &@valuation.Exercise = @valuation.AmericanExercise::new(
      today, maturity,
    )
    for exercise in [european_exercise, american_exercise] {
      for option_type in [@valuation.Call, @valuation.Put] {
        let spread_option = @options.BasketOption::new(
          @options.SpreadBasketPayoff::new(
            @instruments.PlainVanillaPayoff::new(option_type, 5.0),
          ),
          exercise,
        )
        spread_option.set_pricing_engine(two_dim_engine)
        let expected = @valuation.Instrument::npv(spread_option)
        spread_option.set_pricing_engine(n_dim_engine)
        let calculated = @valuation.Instrument::npv(spread_option)
        assert_true((expected - calculated).abs() <= 0.2)

        let average_option = @options.BasketOption::new(
          @options.AverageBasketPayoff::new(
            @instruments.PlainVanillaPayoff::new(option_type, 200.0),
            @linear_algebra.QlArray::from_buffer([1.5, 0.5]),
          ),
          exercise,
        )
        average_option.set_pricing_engine(two_dim_engine)
        let average_expected = @valuation.Instrument::npv(average_option)
        average_option.set_pricing_engine(n_dim_engine)
        let average_calculated = @valuation.Instrument::npv(average_option)
        assert_true((average_expected - average_calculated).abs() <= 0.2)
      }
    }
  })
}

///|
test "basketoption.cpp::testFdmAmericanBasketOptions" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 10, 28)
    let maturity = today.add_period(@time.Period::new(9, @time.Months))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let rate_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    rate_handle.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.1, day_counter)),
    )
    let process_data = [
      (100.0, 0.02, 0.4),
      (25.0, 0.035, 0.5),
      (90.0, 0.08, 0.25),
    ]
    let processes = process_data.map(data => {
      let (spot, dividend, volatility) = data
      let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      dividend_handle.link_to(
        Some(@yield.FlatForward::with_rate(today, dividend, day_counter)),
      )
      let volatility_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      volatility_handle.link_to(
        Some(
          @equityfx.BlackConstantVol::new(
            today,
            @time.Calendar::new(),
            volatility,
            day_counter,
          ),
        ),
      )
      @equity.GeneralizedBlackScholesProcess::new(
        @quotes.make_quote_handle(spot),
        dividend_handle,
        rate_handle,
        volatility_handle,
      )
    })
    let correlation = @linear_algebra.Matrix::from_rows([
      [1.0, 0.2, 0.6],
      [0.2, 1.0, -0.3],
      [0.6, -0.3, 1.0],
    ])
    let option = @options.BasketOption::new(
      @options.AverageBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Put, -30.0),
        @linear_algebra.QlArray::from_buffer([1.0, -2.0, -1.0]),
      ),
      @valuation.AmericanExercise::new(today, maturity),
    )
    option.set_pricing_engine(
      @basket.ChoiBasketEngine::new(processes, correlation, lambda=40.0),
    )
    let expected = 15.1858
    option.set_pricing_engine(
      @basket.FdndimBlackScholesVanillaEngine::new(
        processes,
        correlation,
        [20, 20, 20],
        t_grid=15,
      ),
    )
    let calculated = @valuation.Instrument::npv(option)
    assert_true((calculated - expected).abs() <= 0.01)
  })
}

///|

///|
test "basketoption.cpp::testOneDAmericanValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 7, 3)
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let spot_quote = @quotes.SimpleQuote::new(Some(80.0))
    let dividend_quote = @quotes.SimpleQuote::new(Some(0.0))
    let rate_quote = @quotes.SimpleQuote::new(Some(0.06))
    let volatility_quote = @quotes.SimpleQuote::new(Some(0.4))
    let spot_handle = @quotes.quote_handle(spot_quote)
    let dividend_quote_handle = @quotes.quote_handle(dividend_quote)
    let rate_quote_handle = @quotes.quote_handle(rate_quote)
    let volatility_quote_handle = @quotes.quote_handle(volatility_quote)
    let dividend_curve = @yield.FlatForward::new(
      today,
      dividend_quote_handle,
      day_counter~,
    )
    let rate_curve = @yield.FlatForward::new(
      today,
      rate_quote_handle,
      day_counter~,
    )
    let volatility_curve = @equityfx.BlackConstantVol::with_reference_date_quote(
      today,
      @time.Calendar::new(),
      volatility_quote_handle,
      day_counter,
    )
    let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    dividend_handle.link_to(Some(dividend_curve))
    let rate_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    rate_handle.link_to(Some(rate_curve))
    let volatility_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    volatility_handle.link_to(Some(volatility_curve))
    let process = @equity.GeneralizedBlackScholesProcess::new(
      spot_handle, dividend_handle, rate_handle, volatility_handle,
    )
    let process_array = @multi.StochasticProcessArray::new(
      [process],
      @linear_algebra.Matrix::from_rows([[1.0]]),
    )
    let cases = [
      (100.0, 80.0, 0.0, 0.06, 0.5, 0.4, 21.6059),
      (100.0, 85.0, 0.0, 0.06, 0.5, 0.4, 18.0374),
      (100.0, 90.0, 0.0, 0.06, 0.5, 0.4, 14.9187),
      (100.0, 95.0, 0.0, 0.06, 0.5, 0.4, 12.2314),
      (100.0, 100.0, 0.0, 0.06, 0.5, 0.4, 9.9458),
      (100.0, 105.0, 0.0, 0.06, 0.5, 0.4, 8.0281),
      (100.0, 110.0, 0.0, 0.06, 0.5, 0.4, 6.4352),
      (100.0, 115.0, 0.0, 0.06, 0.5, 0.4, 5.1265),
      (100.0, 120.0, 0.0, 0.06, 0.5, 0.4, 4.0611),
      (40.0, 36.0, 0.0, 0.06, 1.0, 0.2, 4.478),
      (40.0, 36.0, 0.0, 0.06, 2.0, 0.2, 4.840),
      (40.0, 36.0, 0.0, 0.06, 1.0, 0.4, 7.101),
      (40.0, 36.0, 0.0, 0.06, 2.0, 0.4, 8.508),
      (40.0, 38.0, 0.0, 0.06, 1.0, 0.2, 3.250),
      (40.0, 38.0, 0.0, 0.06, 2.0, 0.2, 3.745),
      (40.0, 38.0, 0.0, 0.06, 1.0, 0.4, 6.148),
      (40.0, 38.0, 0.0, 0.06, 2.0, 0.4, 7.670),
      (40.0, 40.0, 0.0, 0.06, 1.0, 0.2, 2.314),
      (40.0, 40.0, 0.0, 0.06, 2.0, 0.2, 2.885),
      (40.0, 40.0, 0.0, 0.06, 1.0, 0.4, 5.312),
      (40.0, 40.0, 0.0, 0.06, 2.0, 0.4, 6.920),
      (40.0, 42.0, 0.0, 0.06, 1.0, 0.2, 1.617),
      (40.0, 42.0, 0.0, 0.06, 2.0, 0.2, 2.212),
      (40.0, 42.0, 0.0, 0.06, 1.0, 0.4, 4.582),
      (40.0, 42.0, 0.0, 0.06, 2.0, 0.4, 6.248),
      (40.0, 44.0, 0.0, 0.06, 1.0, 0.2, 1.110),
      (40.0, 44.0, 0.0, 0.06, 2.0, 0.2, 1.690),
      (40.0, 44.0, 0.0, 0.06, 1.0, 0.4, 3.948),
      (40.0, 44.0, 0.0, 0.06, 2.0, 0.4, 5.647),
    ]
    let slices = [(0, 5), (5, 11), (11, 17), (17, 23), (23, 29)]
    for (from, to) in slices {
      let engine = @basket.MakeMCAmericanBasketEngine::new(process_array)
        .withSteps(52)
        .withAntitheticVariate()
        .withSamples(10000)
        .withCalibrationSamples(2500)
        .withSeed(0)
        .build()
      for index in from..<to {
        let (strike, spot, dividend, rate, years, volatility, expected) = cases[index]
        spot_quote.set_value(spot)
        dividend_quote.set_value(dividend)
        rate_quote.set_value(rate)
        volatility_quote.set_value(volatility)
        let expiry = today.add_days((years * 360.0).to_int())
        let option = @options.BasketOption::new(
          @options.MaxBasketPayoff::new(
            @instruments.PlainVanillaPayoff::new(@valuation.Put, strike),
          ),
          @valuation.AmericanExercise::new(today, expiry),
        )
        option.set_pricing_engine(engine)
        let calculated = @valuation.Instrument::npv(option)
        assert_true((calculated - expected).abs() / spot <= 1.0e-2)
      }
    }
  })
}

///|
test "basketoption.cpp::testBarraquandThreeValues" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 7, 3)
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let cases = [
      (35.0, 1.0, 0.0, 0.00, 0.00),
      (40.0, 1.0, 0.0, 0.13, 0.23),
      (45.0, 1.0, 0.0, 2.26, 5.00),
      (40.0, 4.0, 0.0, 0.25, 0.44),
      (45.0, 4.0, 0.0, 1.55, 5.00),
      (45.0, 7.0, 0.0, 1.41, 5.00),
      (40.0, 7.0, 0.5, 0.91, 1.19),
    ]
    for (strike, years, rho, european_expected, american_expected) in cases {
      let rate_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      rate_handle.link_to(
        Some(@yield.FlatForward::with_rate(today, 0.05, day_counter)),
      )
      let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      dividend_handle.link_to(
        Some(@yield.FlatForward::with_rate(today, 0.0, day_counter)),
      )
      let processes = Array::makei(3, index => {
        let volatility = [0.2, 0.3, 0.5][index]
        let volatility_handle : @observe.Handle[
          &@equityfx.BlackVolTermStructure,
        ] = @observe.Handle::new(curve => @observe.Observable::node(curve))
        volatility_handle.link_to(
          Some(
            @equityfx.BlackConstantVol::new(
              today,
              @time.Calendar::new(),
              volatility,
              day_counter,
            ),
          ),
        )
        @equity.GeneralizedBlackScholesProcess::new(
          @quotes.make_quote_handle(40.0),
          dividend_handle,
          rate_handle,
          volatility_handle,
        )
      })
      let correlation = @linear_algebra.Matrix::from_rows(
        Array::makei(3, i => {
          Array::makei(3, j => if i == j { 1.0 } else { rho })
        }),
      )
      let stochastic_processes : Array[&@processes.StochasticProcess1D] = processes.map(process =>
          process,
      )
      let process = @multi.StochasticProcessArray::new(
        stochastic_processes, correlation,
      )
      let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, strike)
      let basket_payoff = @options.MaxBasketPayoff::new(payoff)
      let expiry = today.add_days((years * 30.0).to_int())
      let european_option = @options.BasketOption::new(
        basket_payoff,
        @valuation.EuropeanExercise::new(expiry),
      )
      let low_discrepancy = @montecarlo.MultiVariate::from_low_discrepancy(
        @randomnumbers.low_discrepancy(),
      )
      let qmc_engine = @basket.MakeMCEuropeanBasketEngine::with_policies(
          process,
          low_discrepancy,
          @statistics.GenericRiskStatistics::new,
        )
        .withStepsPerYear(1)
        .withSamples(8091)
        .withSeed(42)
        .build()
      european_option.set_pricing_engine(qmc_engine)
      let european_calculated = @valuation.Instrument::npv(european_option)
      assert_true(
        (european_calculated - european_expected).abs() / 40.0 <= 0.01,
      )

      let american_option = @options.BasketOption::new(
        basket_payoff,
        @valuation.AmericanExercise::new(today, expiry),
      )
      let american_engine = @basket.MakeMCAmericanBasketEngine::new(process)
        .withSteps(500)
        .withAntitheticVariate()
        .withSamples(1000)
        .withCalibrationSamples(250)
        .withSeed(1)
        .build()
      american_option.set_pricing_engine(american_engine)
      let american_calculated = @valuation.Instrument::npv(american_option)
      assert_true(
        (american_calculated - american_expected).abs() / 40.0 <= 0.01,
      )
    }
  })
}

///|
test "basketoption.cpp::testPDEvsApproximations" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 2, 5)
    let maturity = today.add_period(@time.Period::new(6, @time.Months))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let rate_quote = @quotes.SimpleQuote::new(Some(0.05))
    let rate_quote_handle = @quotes.quote_handle(rate_quote)
    let rate_curve = @yield.FlatForward::new(
      today,
      rate_quote_handle,
      day_counter~,
    )
    let rate_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    rate_handle.link_to(Some(rate_curve))
    let spot1_handle = @quotes.make_quote_handle(100.0)
    let spot2_quote = @quotes.SimpleQuote::new(Some(100.0))
    let spot2_handle = @quotes.quote_handle(spot2_quote)
    let vol1_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    vol1_handle.link_to(
      Some(
        @equityfx.BlackConstantVol::new(
          today,
          @time.Calendar::new(),
          0.25,
          day_counter,
        ),
      ),
    )
    let vol2_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    vol2_handle.link_to(
      Some(
        @equityfx.BlackConstantVol::new(
          today,
          @time.Calendar::new(),
          0.4,
          day_counter,
        ),
      ),
    )
    let process1 = @equity.GeneralizedBlackScholesProcess::new(
      spot1_handle, rate_handle, rate_handle, vol1_handle,
    )
    let process2 = @equity.GeneralizedBlackScholesProcess::new(
      spot2_handle, rate_handle, rate_handle, vol2_handle,
    )
    let statistics_kirk = @statistics.IncrementalStatistics::new()
    let statistics_bs = @statistics.IncrementalStatistics::new()
    let statistics_os_first = @statistics.IncrementalStatistics::new()
    let statistics_os_second = @statistics.IncrementalStatistics::new()
    let statistics_pearson = @statistics.IncrementalStatistics::new()
    let statistics_copula = @statistics.IncrementalStatistics::new()
    for option_type in [@valuation.Call, @valuation.Put] {
      for rho in [-0.75, 0.0, 0.9] {
        let kirk = @basket.KirkEngine::new(process1, process2, rho)
        let bs = @basket.BjerksundStenslandSpreadEngine::new(
          process1, process2, rho,
        )
        let os_first = @basket.OperatorSplittingSpreadEngine::new(
          process1,
          process2,
          rho,
          order=@basket.Order::First,
        )
        let os_second = @basket.OperatorSplittingSpreadEngine::new(
          process1,
          process2,
          rho,
          order=@basket.Order::Second,
        )
        let pearson = @basket.PearsonSpreadEngine::new(process1, process2, rho)
        let copula = @basket.GaussianCopulaSpreadEngine::new(
          process1, process2, rho,
        )
        let fd = @basket.Fd2dBlackScholesVanillaEngine::new(
          process1,
          process2,
          rho,
          x_grid=50,
          y_grid=50,
          t_grid=15,
        )
        let option = @options.BasketOption::new(
          @options.SpreadBasketPayoff::new(
            @instruments.PlainVanillaPayoff::new(option_type, 5.0),
          ),
          @valuation.EuropeanExercise::new(maturity),
        )
        for rate in [0.0, 0.05, 0.2] {
          rate_quote.set_value(rate)
          for spot in [75.0, 90.0, 100.0, 105.0, 175.0] {
            spot2_quote.set_value(spot)
            option.set_pricing_engine(fd)
            let fd_npv = @valuation.Instrument::npv(option)
            option.set_pricing_engine(kirk)
            statistics_kirk.add(@valuation.Instrument::npv(option) - fd_npv)
            option.set_pricing_engine(bs)
            statistics_bs.add(@valuation.Instrument::npv(option) - fd_npv)
            option.set_pricing_engine(os_first)
            statistics_os_first.add(@valuation.Instrument::npv(option) - fd_npv)
            option.set_pricing_engine(os_second)
            statistics_os_second.add(
              @valuation.Instrument::npv(option) - fd_npv,
            )
            option.set_pricing_engine(pearson)
            statistics_pearson.add(@valuation.Instrument::npv(option) - fd_npv)
            option.set_pricing_engine(copula)
            statistics_copula.add(@valuation.Instrument::npv(option) - fd_npv)
          }
        }
      }
    }
    assert_true(statistics_kirk.standard_deviation() <= 0.03)
    assert_true(statistics_bs.standard_deviation() <= 0.02)
    assert_true(statistics_os_first.standard_deviation() <= 0.02)
    assert_true(statistics_os_second.standard_deviation() <= 0.02)
    assert_true(statistics_pearson.standard_deviation() <= 0.02)
    assert_true(statistics_copula.standard_deviation() <= 0.02)
  })
}

///|
test "basketoption.cpp::testSpreadAndBasketBenchmarks" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 9, 26)
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    @observe.Settings::set(evaluation_date=Some(today))
    let rate_handle = (rate : Double) => {
      let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      handle.link_to(
        Some(@yield.FlatForward::with_rate(today, rate, day_counter)),
      )
      handle
    }
    let vol_handle = (vol : Double) => {
      let handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      handle.link_to(
        Some(
          @equityfx.BlackConstantVol::new(
            today,
            @time.Calendar::new(),
            vol,
            day_counter,
          ),
        ),
      )
      handle
    }
    let rate = rate_handle(0.10)
    let dividend = rate_handle(0.05)
    let process1 = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.make_quote_handle(100.0),
      dividend,
      rate,
      vol_handle(0.20),
    )
    let process2 = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.make_quote_handle(96.0),
      dividend,
      rate,
      vol_handle(0.10),
    )
    let processes = [process1, process2]
    let rho = @linear_algebra.Matrix::from_rows([[1.0, 0.5], [0.5, 1.0]])
    let exercise = @valuation.EuropeanExercise::new(
      today.add_period(@time.Period::new(1, @time.Years)),
    )
    let strikes = [0.4, 0.8, 1.2, 1.6, 2.0, 2.4, 2.8, 3.2, 3.6, 4.0]
    let expected = [
      4.86947800209291, 5.033945997085957, 5.201706979594268, 5.37275466121791, 5.547081033918743,
      5.724676404140546, 5.905529429073141, 6.08962715491645, 6.276955056999568,
      6.467497081609649,
    ]
    let payoff = (strike : Double) => {
      @options.SpreadBasketPayoff::new(
        @instruments.PlainVanillaPayoff::new(@valuation.Put, strike),
      )
    }
    let check_engine = (
      engine : &@options.BasketOptionEngine,
      tolerance : Double,
    ) => {
      let mut sum = 0.0
      for i in 0..<strikes.length() {
        let option = @options.BasketOption::new(payoff(strikes[i]), exercise)
        option.set_pricing_engine(engine)
        let value = @valuation.Instrument::npv(option)
        let diff = value - expected[i]
        sum += diff * diff
      }
      let rmse = (sum / strikes.length().to_double()).sqrt()
      assert_true(rmse <= tolerance)
    }
    check_engine(
      @basket.ChoiBasketEngine::new(
        processes,
        rho,
        lambda=20.0,
        max_nr_integration_steps=8192,
      ),
      0.000910885,
    )
    check_engine(
      @basket.ChoiBasketEngine::new(
        processes,
        rho,
        lambda=20.0,
        max_nr_integration_steps=8192,
        control_variate=true,
      ),
      0.00114369,
    )
    let stochastic_processes : Array[&@processes.StochasticProcess1D] = processes.map(process =>
        process,
    )
    let process_array = @multi.StochasticProcessArray::new(
      stochastic_processes, rho,
    )
    let qmc_engine = @basket.MakeMCEuropeanBasketEngine::with_policies(
        process_array,
        @montecarlo.MultiVariate::from_low_discrepancy(
          @randomnumbers.low_discrepancy(),
        ),
        @statistics.GenericRiskStatistics::new,
      )
      .withSteps(1)
      .withSamples(4095)
      .withSeed(12345)
      .build()
    check_engine(qmc_engine, 1.4431)
    check_engine(@basket.DengLiZhouBasketEngine::new(processes, rho), 0.3148515)
    check_engine(
      @basket.PearsonSpreadEngine::new(process1, process2, 0.5),
      0.0025,
    )
    check_engine(@basket.KirkEngine::new(process1, process2, 0.5), 0.153365)
    check_engine(
      @basket.BjerksundStenslandSpreadEngine::new(process1, process2, 0.5),
      0.1112115,
    )
    check_engine(
      @basket.OperatorSplittingSpreadEngine::new(
        process1,
        process2,
        0.5,
        order=@basket.Order::First,
      ),
      0.0203159,
    )
    check_engine(
      @basket.OperatorSplittingSpreadEngine::new(
        process1,
        process2,
        0.5,
        order=@basket.Order::Second,
      ),
      0.001586295,
    )
  })
}
