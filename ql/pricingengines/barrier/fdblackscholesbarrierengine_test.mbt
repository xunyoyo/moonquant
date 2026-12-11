// Ported from QuantLib v1.44 ql/pricingengines/barrier/fdblackscholesbarrierengine.cpp.
// Ported from QuantLib v1.44 test-suite/fdheston.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008, 2009 Ralph Schreyer
// Copyright (C) 2008, 2009, 2014 Klaus Spanderen
// Copyright (C) 2014 Johannes Göttker-Schnetmann

///|
test "Black-Scholes finite differences match analytic down-and-out pricing" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2025, 8, 8)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @test_daycounters.Actual360::new().to_day_counter()
    let risk_free_curve = @test_yield.FlatForward::with_rate(
      today, 0.08, day_counter,
    )
    let dividend_curve = @test_yield.FlatForward::with_rate(
      today, 0.04, day_counter,
    )
    let volatility_curve = @test_equityfx.BlackConstantVol::with_reference_date_quote(
      today,
      @test_time.Calendar::new(
        implementation=Some(@test_calendars.WeekendsOnly::new()),
      ),
      @test_quotes.quote_handle(@test_quotes.SimpleQuote::new(Some(0.25))),
      day_counter,
    )
    let risk_free : @test_observe.Handle[&@test_yield.YieldTermStructure] = @test_observe.Handle::new(curve => {
        @test_observe.Observable::node(curve)
      },
    )
    risk_free.link_to(Some(risk_free_curve))
    let dividend : @test_observe.Handle[&@test_yield.YieldTermStructure] = @test_observe.Handle::new(curve => {
        @test_observe.Observable::node(curve)
      },
    )
    dividend.link_to(Some(dividend_curve))
    let volatility : @test_observe.Handle[&@test_equityfx.BlackVolTermStructure] = @test_observe.Handle::new(curve => {
        @test_observe.Observable::node(curve)
      },
    )
    volatility.link_to(Some(volatility_curve))
    let process = @test_equity.GeneralizedBlackScholesProcess::new(
      @test_quotes.quote_handle(@test_quotes.SimpleQuote::new(Some(100.0))),
      dividend,
      risk_free,
      volatility,
    )
    let exercise = @test_valuation.EuropeanExercise::new(today.add_days(180))
    let payoff = @test_instruments.PlainVanillaPayoff::new(
      @test_valuation.Call,
      90.0,
    )
    let option = @test_options.BarrierOption::new(
      @test_instruments.DownOut,
      95.0,
      3.0,
      payoff,
      exercise,
    )
    option.set_pricing_engine(
      FdBlackScholesBarrierEngine::new(process, t_grid=200, x_grid=101),
    )
    let value = @test_valuation.Instrument::npv(option)
    assert_true(value > 0.0)
    assert_true(option.option.delta() > 0.0)
    assert_true(option.option.gamma() < 0.0)
    assert_true(option.option.theta() < 0.0)
    option.set_pricing_engine(AnalyticBarrierEngine::new(process))
    let expected = @test_valuation.Instrument::npv(option)
    @testkit.assert_close_fraction(value, expected, 0.0025)
  })
}
