// Ported from QuantLib v1.44 test-suite/twoassetbarrieroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 StatPro Italia srl

///|
test "twoassetbarrieroption.cpp::testHaugValues" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2025, 8, 8)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.Actual360::new().to_day_counter()
    let exercise = @test_valuation.EuropeanExercise::new(today.add_days(180))
    let r = @test_quotes.SimpleQuote::new(None)
    let s1 = @test_quotes.SimpleQuote::new(None)
    let s2 = @test_quotes.SimpleQuote::new(None)
    let q1 = @test_quotes.SimpleQuote::new(None)
    let q2 = @test_quotes.SimpleQuote::new(None)
    let vol1 = @test_quotes.SimpleQuote::new(None)
    let vol2 = @test_quotes.SimpleQuote::new(None)
    let rho = @test_quotes.SimpleQuote::new(None)
    let risk_free = haug_yield_curve(today, r, dc)
    let process1 = @test_equity.GeneralizedBlackScholesProcess::new(
      @test_quotes.quote_handle(s1),
      haug_yield_curve(today, q1, dc),
      risk_free,
      haug_vol_curve(today, vol1, dc),
    )
    let process2 = @test_equity.GeneralizedBlackScholesProcess::new(
      @test_quotes.quote_handle(s2),
      haug_yield_curve(today, q2, dc),
      risk_free,
      haug_vol_curve(today, vol2, dc),
    )
    let engine = @barrier.AnalyticTwoAssetBarrierEngine::new(
      process1,
      process2,
      @test_quotes.quote_handle(rho),
    )
    // All rows use spots 100, dividend yields zero, volatilities 0.2 and rate 0.08.
    let cases = [
      (@test_instruments.DownOut, @test_valuation.Call, 95.0, 90.0, 0.5, 6.6592),
      (@test_instruments.UpOut, @test_valuation.Call, 105.0, 90.0, -0.5, 4.6670),
      (@test_instruments.DownOut, @test_valuation.Put, 95.0, 90.0, -0.5, 0.6184),
      (@test_instruments.UpOut, @test_valuation.Put, 105.0, 100.0, 0.0, 0.8246),
    ]
    for
      (barrier_type, option_type, barrier, strike, correlation, expected) in cases {
      ignore(s1.set_value(100.0))
      ignore(q1.set_value(0.0))
      ignore(vol1.set_value(0.2))
      ignore(s2.set_value(100.0))
      ignore(q2.set_value(0.0))
      ignore(vol2.set_value(0.2))
      ignore(rho.set_value(correlation))
      ignore(r.set_value(0.08))
      let payoff = @test_instruments.PlainVanillaPayoff::new(
        option_type, strike,
      )
      let option = @test_options.TwoAssetBarrierOption::new(
        barrier_type, barrier, payoff, exercise,
      )
      option.set_pricing_engine(engine)
      @testkit.assert_golden(
        @test_valuation.Instrument::npv(option),
        expected,
        atol=4.0e-3,
        rtol=0.0,
      )
    }
  })
}
