// Ported from QuantLib v1.44 test-suite/extensibleoptions.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
test "extensibleoptions.cpp::testAnalyticHolderExtensibleOptionEngine" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let expiry1 = today.add_days(180)
    let expiry2 = today.add_days(270)
    let option_type = @test_valuation.Call
    let payoff = @test_instruments.PlainVanillaPayoff::new(option_type, 100.0)
    let exercise = @test_valuation.EuropeanExercise::new(expiry1)
    let option = @test_options.HolderExtensibleOption::new(
      option_type, 1.0, expiry2, 105.0, payoff, exercise,
    )
    let underlying = @test_quotes.make_quote_handle(100.0)
    let dividends = @test_yield.FlatForward::new(
      today,
      @test_quotes.make_quote_handle(0.0),
      day_counter=dc,
    )
    let risk_free = @test_yield.FlatForward::new(
      today,
      @test_quotes.make_quote_handle(0.08),
      day_counter=dc,
    )
    let volatility = @test_equityfx.BlackConstantVol::with_reference_date_quote(
      today,
      @test_time.Calendar::new(
        implementation=Some(@test_time.NullCalendar::new()),
      ),
      @test_quotes.make_quote_handle(0.25),
      dc,
    )
    let dividend_handle : @test_observe.Handle[&@test_yield.YieldTermStructure] = @test_observe.Handle::new(curve => {
        @test_observe.Observable::node(curve)
      },
    )
    dividend_handle.link_to(Some(dividends))
    let risk_free_handle : @test_observe.Handle[&@test_yield.YieldTermStructure] = @test_observe.Handle::new(curve => {
        @test_observe.Observable::node(curve)
      },
    )
    risk_free_handle.link_to(Some(risk_free))
    let vol_handle : @test_observe.Handle[&@test_equityfx.BlackVolTermStructure] = @test_observe.Handle::new(curve => {
        @test_observe.Observable::node(curve)
      },
    )
    vol_handle.link_to(Some(volatility))
    let merton = @test_equity.BlackScholesMertonProcess::new(
      underlying, dividend_handle, risk_free_handle, vol_handle,
    )
    guard @test_equity.as_generalized_black_scholes_process(merton)
      is Some(process) else {
      fail("expected a generalized Black-Scholes process")
    }
    option.set_pricing_engine(
      AnalyticHolderExtensibleOptionEngine::new(process),
    )
    @testkit.assert_golden(
      @test_valuation.Instrument::npv(option),
      9.4233,
      atol=1.0e-4,
      rtol=0.0,
    )
  })
}

///|
test "extensibleoptions.cpp::testAnalyticWriterExtensibleOptionEngine" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let expiry1 = today.add_days(180)
    let expiry2 = today.add_days(270)
    let process = exotic_test_process(today, 80.0, 0.0, 0.10, 0.30, dc)
    let option_type = @test_valuation.Call
    let payoff1 = @test_instruments.PlainVanillaPayoff::new(option_type, 90.0)
    let exercise1 = @test_valuation.EuropeanExercise::new(expiry1)
    let payoff2 = @test_instruments.PlainVanillaPayoff::new(option_type, 82.0)
    let exercise2 = @test_valuation.EuropeanExercise::new(expiry2)
    let option = @test_options.WriterExtensibleOption::new(
      payoff1, exercise1, payoff2, exercise2,
    )
    option.set_pricing_engine(
      AnalyticWriterExtensibleOptionEngine::new(process),
    )
    @testkit.assert_golden(
      @test_valuation.Instrument::npv(option),
      6.8238,
      atol=1.0e-4,
      rtol=0.0,
    )
  })
}
