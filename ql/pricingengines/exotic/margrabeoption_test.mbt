// Ported from QuantLib v1.44 test-suite/chooseroption.cpp.
// Ported from QuantLib v1.44 test-suite/twoassetcorrelationoption.cpp.
// Ported from QuantLib v1.44 test-suite/margrabeoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis
// Copyright (C) 2014 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
fn exotic_test_process(
  today : @test_time.Date,
  spot : Double,
  dividend_rate : Double,
  risk_free_rate : Double,
  volatility : Double,
  day_counter : @test_time.DayCounter,
) -> @test_equity.GeneralizedBlackScholesProcess raise {
  let spot_handle : @test_observe.Handle[&@test_quotes.Quote] = @test_observe.Handle::new(fn(
      quote : &@test_quotes.Quote,
    ) {
      @test_observe.Observable::node(quote)
    },
  )
  spot_handle.link_to(Some(@test_quotes.SimpleQuote::new(Some(spot))))
  let dividend_curve = @test_yield.FlatForward::with_rate(
    today, dividend_rate, day_counter,
  )
  let dividend_handle : @test_observe.Handle[&@test_yield.YieldTermStructure] = @test_observe.Handle::new(fn(
      curve : &@test_yield.YieldTermStructure,
    ) {
      @test_observe.Observable::node(curve)
    },
  )
  dividend_handle.link_to(Some(dividend_curve))
  let risk_free_curve = @test_yield.FlatForward::with_rate(
    today, risk_free_rate, day_counter,
  )
  let risk_free_handle : @test_observe.Handle[&@test_yield.YieldTermStructure] = @test_observe.Handle::new(fn(
      curve : &@test_yield.YieldTermStructure,
    ) {
      @test_observe.Observable::node(curve)
    },
  )
  risk_free_handle.link_to(Some(risk_free_curve))
  let null_calendar : &@test_time.CalendarImpl = @test_time.NullCalendar::new()
  let vol_curve = @test_equityfx.BlackConstantVol::new(
    today,
    @test_time.Calendar::new(implementation=Some(null_calendar)),
    volatility,
    day_counter,
  )
  let volatility_handle : @test_observe.Handle[
    &@test_equityfx.BlackVolTermStructure,
  ] = @test_observe.Handle::new(fn(
    curve : &@test_equityfx.BlackVolTermStructure,
  ) {
    @test_observe.Observable::node(curve)
  })
  volatility_handle.link_to(Some(vol_curve))
  @test_equity.GeneralizedBlackScholesProcess::new(
    spot_handle, dividend_handle, risk_free_handle, volatility_handle,
  )
}

///|
fn margrabe_test_option(
  today : @test_time.Date,
  expiry : @test_time.Date,
  s1 : Double,
  s2 : Double,
  q1 : Double,
  q2 : Double,
  r : Double,
  vol1 : Double,
  vol2 : Double,
  correlation : Double,
) -> @test_options.MargrabeOption raise {
  let dc = @daycounters.Actual360::new().to_day_counter()
  let exercise = @test_valuation.EuropeanExercise::new(expiry)
  let option = @test_options.MargrabeOption::new(1, 1, exercise)
  let process1 = exotic_test_process(today, s1, q1, r, vol1, dc)
  let process2 = exotic_test_process(today, s2, q2, r, vol2, dc)
  option.set_pricing_engine(
    AnalyticEuropeanMargrabeEngine::new(process1, process2, correlation),
  )
  option
}

///|
test "chooseroption.cpp::testAnalyticSimpleChooserEngine" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let process = exotic_test_process(today, 50.0, 0.0, 0.08, 0.25, dc)
    let exercise = @test_valuation.EuropeanExercise::new(today.add_days(180))
    let option = @test_options.SimpleChooserOption::new(
      today.add_days(90),
      50.0,
      exercise,
    )
    let engine = AnalyticSimpleChooserEngine::new(process)
    option.set_pricing_engine(engine)
    @testkit.assert_golden(
      @test_valuation.Instrument::npv(option),
      6.1071,
      atol=3.0e-5,
      rtol=0.0,
    )
  })
}

///|
test "chooseroption.cpp::testAnalyticComplexChooserEngine" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let process = exotic_test_process(today, 50.0, 0.05, 0.10, 0.35, dc)
    let choose_date = today.add_days(90)
    let call_exercise = @test_valuation.EuropeanExercise::new(
      today.add_days(270),
    )
    let put_exercise = @test_valuation.EuropeanExercise::new(
      today.add_days(300),
    )
    let option = @test_options.ComplexChooserOption::new(
      choose_date, 55.0, 48.0, call_exercise, put_exercise,
    )
    let engine = AnalyticComplexChooserEngine::new(process)
    option.set_pricing_engine(engine)
    @testkit.assert_golden(
      @test_valuation.Instrument::npv(option),
      6.0508,
      atol=1.0e-4,
      rtol=0.0,
    )
  })
}

///|
test "twoassetcorrelationoption.cpp::testAnalyticEngine" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let process1 = exotic_test_process(today, 52.0, 0.0, 0.1, 0.2, dc)
    let process2 = exotic_test_process(today, 65.0, 0.0, 0.1, 0.3, dc)
    let exercise = @test_valuation.EuropeanExercise::new(today.add_days(180))
    let option = @test_options.TwoAssetCorrelationOption::new(
      @test_valuation.Call,
      50.0,
      70.0,
      exercise,
    )
    let correlation = @test_quotes.handle_from_variant(@test_quotes.Value(0.75))
    let engine = AnalyticTwoAssetCorrelationEngine::new(
      process1, process2, correlation,
    )
    option.set_pricing_engine(engine)
    @testkit.assert_golden(
      @test_valuation.Instrument::npv(option),
      4.7073,
      atol=1.0e-4,
      rtol=0.0,
    )
  })
}

///|
test "margrabeoption.cpp::testEuroExchangeTwoAssets" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let rows : Array[
      (
        Double,
        Double,
        Int32,
        Int32,
        Double,
        Double,
        Double,
        Double,
        Double,
        Double,
        Double,
        Double,
        Double,
        Double,
        Double,
        Double,
        Double,
        Double,
        Double,
      ),
    ] = [
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.15, -0.50, 2.125, 0.841,
        -0.818, 0.112, 0.135, -2.043, 0.0, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.20, -0.50, 2.199, 0.813,
        -0.784, 0.109, 0.132, -2.723, 0.0, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.25, -0.50, 2.283, 0.788,
        -0.753, 0.105, 0.126, -3.419, 0.0, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.15, 0.00, 2.045, 0.883,
        -0.870, 0.108, 0.131, -1.168, 0.0, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.20, 0.00, 2.091, 0.857,
        -0.838, 0.112, 0.135, -1.698, 0.0, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.25, 0.00, 2.152, 0.830,
        -0.805, 0.111, 0.134, -2.302, 0.0, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.15, 0.50, 1.974, 0.946,
        -0.942, 0.079, 0.096, -0.126, 0.0, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.20, 0.50, 1.989, 0.929,
        -0.922, 0.092, 0.111, -0.398, 0.0, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.25, 0.50, 2.019, 0.902,
        -0.891, 0.104, 0.125, -0.838, 0.0, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.15, -0.50, 2.762, 0.672,
        -0.602, 0.072, 0.087, -1.207, 0.0, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.20, -0.50, 2.989, 0.661,
        -0.578, 0.064, 0.078, -1.457, 0.0, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.25, -0.50, 3.228, 0.653,
        -0.557, 0.058, 0.070, -1.712, 0.0, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.15, 0.00, 2.479, 0.695,
        -0.640, 0.085, 0.102, -0.874, 0.0, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.20, 0.00, 2.650, 0.680,
        -0.616, 0.077, 0.093, -1.078, 0.0, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.25, 0.00, 2.847, 0.668,
        -0.592, 0.069, 0.083, -1.302, 0.0, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.15, 0.50, 2.138, 0.746,
        -0.713, 0.106, 0.128, -0.416, 0.0, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.20, 0.50, 2.231, 0.728,
        -0.689, 0.099, 0.120, -0.550, 0.0, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.25, 0.50, 2.374, 0.707,
        -0.659, 0.090, 0.109, -0.741, 0.0, 1.0e-3,
      ),
      (
        22.0, 10.0, 1, 2, 0.06, 0.04, 0.10, 0.50, 0.20, 0.15, 0.50, 2.138, 0.746,
        -1.426, 0.106, 0.255, -0.987, 0.0, 1.0e-3,
      ),
      (
        11.0, 20.0, 2, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.20, 0.50, 2.231, 1.455,
        -0.689, 0.198, 0.120, 0.410, 0.0, 1.0e-3,
      ),
      (
        11.0, 10.0, 2, 2, 0.06, 0.04, 0.10, 0.50, 0.20, 0.25, 0.50, 2.374, 1.413,
        -1.317, 0.181, 0.219, -0.336, 0.0, 1.0e-3,
      ),
    ]
    for
      (
        s1,
        s2,
        quantity1,
        quantity2,
        q1,
        q2,
        r,
        t,
        vol1,
        vol2,
        correlation,
        expected,
        delta1,
        delta2,
        gamma1,
        gamma2,
        theta,
        rho_greek,
        tolerance,
      ) in rows {
      let expiry = today.add_days((360.0 * t).to_int())
      let exercise = @test_valuation.EuropeanExercise::new(expiry)
      let process1 = exotic_test_process(today, s1, q1, r, vol1, dc)
      let process2 = exotic_test_process(today, s2, q2, r, vol2, dc)
      let option = @test_options.MargrabeOption::new(
        quantity1, quantity2, exercise,
      )
      option.set_pricing_engine(
        AnalyticEuropeanMargrabeEngine::new(process1, process2, correlation),
      )
      @testkit.assert_golden(
        @test_valuation.Instrument::npv(option),
        expected,
        atol=tolerance,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @test_options.MargrabeOption::delta1(option),
        delta1,
        atol=tolerance,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @test_options.MargrabeOption::delta2(option),
        delta2,
        atol=tolerance,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @test_options.MargrabeOption::gamma1(option),
        gamma1,
        atol=tolerance,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @test_options.MargrabeOption::gamma2(option),
        gamma2,
        atol=tolerance,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @test_instruments.MultiAssetOption::theta(option.option),
        theta,
        atol=tolerance,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @test_instruments.MultiAssetOption::rho(option.option),
        rho_greek,
        atol=tolerance,
        rtol=0.0,
      )
    }
  })
}

///|
test "margrabeoption.cpp::testAmericanExchangeTwoAssets" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let rows : Array[
      (
        Double,
        Double,
        Int32,
        Int32,
        Double,
        Double,
        Double,
        Double,
        Double,
        Double,
        Double,
        Double,
        Double,
      ),
    ] = [
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.15, -0.50, 2.1357, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.20, -0.50, 2.2074, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.25, -0.50, 2.2902, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.15, 0.00, 2.0592, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.20, 0.00, 2.1032, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.25, 0.00, 2.1618, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.15, 0.50, 2.0001, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.20, 0.50, 2.0110, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.10, 0.20, 0.25, 0.50, 2.0359, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.15, -0.50, 2.8051, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.20, -0.50, 3.0288, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.25, -0.50, 3.2664, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.15, 0.00, 2.5282, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.20, 0.00, 2.6945, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.25, 0.00, 2.8893, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.15, 0.50, 2.2053, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.20, 0.50, 2.2906, 1.0e-3,
      ),
      (
        22.0, 20.0, 1, 1, 0.06, 0.04, 0.10, 0.50, 0.20, 0.25, 0.50, 2.4261, 1.0e-3,
      ),
    ]
    for
      (
        s1,
        s2,
        quantity1,
        quantity2,
        q1,
        q2,
        r,
        t,
        vol1,
        vol2,
        correlation,
        expected,
        tolerance,
      ) in rows {
      let expiry = today.add_days((360.0 * t).to_int())
      let exercise = @test_valuation.AmericanExercise::new(today, expiry)
      let process1 = exotic_test_process(today, s1, q1, r, vol1, dc)
      let process2 = exotic_test_process(today, s2, q2, r, vol2, dc)
      let option = @test_options.MargrabeOption::new(
        quantity1, quantity2, exercise,
      )
      option.set_pricing_engine(
        AnalyticAmericanMargrabeEngine::new(process1, process2, correlation),
      )
      @testkit.assert_golden(
        @test_valuation.Instrument::npv(option),
        expected,
        atol=tolerance,
        rtol=0.0,
      )
    }
  })
}

///|
test "margrabeoption.cpp::testGreeks" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let q_rates1 : Array[Double] = [0.06, 0.16, 0.04]
    let q_rates2 : Array[Double] = [0.04, 0.14, 0.02]
    let risk_free_rates : Array[Double] = [0.1, 0.2, 0.08]
    let residual_times : Array[Double] = [0.1, 0.5]
    let volatilities2 : Array[Double] = [0.15, 0.20, 0.25]
    for t in residual_times {
      let expiry = today.add_days((360.0 * t).to_int())
      for q_index in 0..<q_rates1.length() {
        let q1 = q_rates1[q_index]
        let q2 = q_rates2[q_index]
        for r in risk_free_rates {
          for vol2 in volatilities2 {
            let vol1 = 0.20
            let s1 = 22.0
            let s2 = 20.0
            let correlation = -0.5
            let option = margrabe_test_option(
              today, expiry, s1, s2, q1, q2, r, vol1, vol2, correlation,
            )
            let value = @test_valuation.Instrument::npv(option)
            if value > s1 * 1.0e-5 {
              let du1 = s1 * 1.0e-4
              let option1_up = margrabe_test_option(
                today,
                expiry,
                s1 + du1,
                s2,
                q1,
                q2,
                r,
                vol1,
                vol2,
                correlation,
              )
              let value1_up = @test_valuation.Instrument::npv(option1_up)
              let delta1_up = @test_options.MargrabeOption::delta1(option1_up)
              let option1_down = margrabe_test_option(
                today,
                expiry,
                s1 - du1,
                s2,
                q1,
                q2,
                r,
                vol1,
                vol2,
                correlation,
              )
              let value1_down = @test_valuation.Instrument::npv(option1_down)
              let delta1_down = @test_options.MargrabeOption::delta1(
                option1_down,
              )
              let expected_delta1 = (value1_up - value1_down) / (2.0 * du1)
              let expected_gamma1 = (delta1_up - delta1_down) / (2.0 * du1)
              let du2 = s2 * 1.0e-4
              let option2_up = margrabe_test_option(
                today,
                expiry,
                s1,
                s2 + du2,
                q1,
                q2,
                r,
                vol1,
                vol2,
                correlation,
              )
              let value2_up = @test_valuation.Instrument::npv(option2_up)
              let delta2_up = @test_options.MargrabeOption::delta2(option2_up)
              let option2_down = margrabe_test_option(
                today,
                expiry,
                s1,
                s2 - du2,
                q1,
                q2,
                r,
                vol1,
                vol2,
                correlation,
              )
              let value2_down = @test_valuation.Instrument::npv(option2_down)
              let delta2_down = @test_options.MargrabeOption::delta2(
                option2_down,
              )
              let expected_delta2 = (value2_up - value2_down) / (2.0 * du2)
              let expected_gamma2 = (delta2_up - delta2_down) / (2.0 * du2)
              let dr = r * 1.0e-4
              let value_rate_up = @test_valuation.Instrument::npv(
                margrabe_test_option(
                  today,
                  expiry,
                  s1,
                  s2,
                  q1,
                  q2,
                  r + dr,
                  vol1,
                  vol2,
                  correlation,
                ),
              )
              let value_rate_down = @test_valuation.Instrument::npv(
                margrabe_test_option(
                  today,
                  expiry,
                  s1,
                  s2,
                  q1,
                  q2,
                  r - dr,
                  vol1,
                  vol2,
                  correlation,
                ),
              )
              let expected_rho = (value_rate_up - value_rate_down) / (2.0 * dr)
              let before = today.sub_days(1)
              let after = today.add_days(1)
              let value_before = @test_valuation.Instrument::npv(
                margrabe_test_option(
                  before, expiry, s1, s2, q1, q2, r, vol1, vol2, correlation,
                ),
              )
              let value_after = @test_valuation.Instrument::npv(
                margrabe_test_option(
                  after, expiry, s1, s2, q1, q2, r, vol1, vol2, correlation,
                ),
              )
              let expected_theta = (value_after - value_before) /
                dc.year_fraction(before, after)
              let tolerance = 1.0e-5 * s1
              @testkit.assert_golden(
                @test_options.MargrabeOption::delta1(option),
                expected_delta1,
                atol=tolerance,
                rtol=0.0,
              )
              @testkit.assert_golden(
                @test_options.MargrabeOption::delta2(option),
                expected_delta2,
                atol=tolerance,
                rtol=0.0,
              )
              @testkit.assert_golden(
                @test_options.MargrabeOption::gamma1(option),
                expected_gamma1,
                atol=tolerance,
                rtol=0.0,
              )
              @testkit.assert_golden(
                @test_options.MargrabeOption::gamma2(option),
                expected_gamma2,
                atol=tolerance,
                rtol=0.0,
              )
              @testkit.assert_golden(
                @test_instruments.MultiAssetOption::rho(option.option),
                expected_rho,
                atol=tolerance,
                rtol=0.0,
              )
              @testkit.assert_golden(
                @test_instruments.MultiAssetOption::theta(option.option),
                expected_theta,
                atol=tolerance,
                rtol=0.0,
              )
            }
          }
        }
      }
    }
  })
}
