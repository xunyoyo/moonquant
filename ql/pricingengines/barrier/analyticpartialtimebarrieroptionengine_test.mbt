// Ported from QuantLib v1.44 test-suite/partialtimebarrieroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
fn partial_time_test_process(
  today : @test_time.Date,
  spot : @test_quotes.SimpleQuote,
  risk_free_rate : Double,
  dividend_rate : Double,
  volatility : Double,
) -> @test_equity.GeneralizedBlackScholesProcess raise {
  let day_counter = @test_daycounters.Actual360::new().to_day_counter()
  let risk_free_curve = @test_yield.FlatForward::with_rate(
    today, risk_free_rate, day_counter,
  )
  let dividend_curve = @test_yield.FlatForward::with_rate(
    today, dividend_rate, day_counter,
  )
  let volatility_curve = @test_equityfx.BlackConstantVol::with_reference_date_quote(
    today,
    @test_time.Calendar::new(
      implementation=Some(@test_calendars.WeekendsOnly::new()),
    ),
    @test_quotes.quote_handle(@test_quotes.SimpleQuote::new(Some(volatility))),
    day_counter,
  )
  let risk_free_handle : @test_observe.Handle[&@test_yield.YieldTermStructure] = @test_observe.Handle::new(curve => {
      @test_observe.Observable::node(curve)
    },
  )
  risk_free_handle.link_to(Some(risk_free_curve))
  let dividend_handle : @test_observe.Handle[&@test_yield.YieldTermStructure] = @test_observe.Handle::new(curve => {
      @test_observe.Observable::node(curve)
    },
  )
  dividend_handle.link_to(Some(dividend_curve))
  let volatility_handle : @test_observe.Handle[
    &@test_equityfx.BlackVolTermStructure,
  ] = @test_observe.Handle::new(curve => @test_observe.Observable::node(curve))
  volatility_handle.link_to(Some(volatility_curve))
  @test_equity.GeneralizedBlackScholesProcess::new(
    @test_quotes.quote_handle(spot),
    dividend_handle,
    risk_free_handle,
    volatility_handle,
  )
}

///|
fn partial_time_option_value(
  engine : &@test_options.PartialTimeBarrierOptionEngine,
  barrier_type : @test_instruments.Barrier,
  range : @test_options.PartialBarrier,
  barrier : Double,
  strike : Double,
  option_type : @test_valuation.OptionType,
  cover_date : @test_time.Date,
  exercise : &@test_valuation.Exercise,
) -> Double raise {
  let payoff = @test_instruments.PlainVanillaPayoff::new(option_type, strike)
  let option = @test_options.PartialTimeBarrierOption::new(
    barrier_type, range, barrier, 0.0, cover_date, payoff, exercise,
  )
  option.set_pricing_engine(engine)
  @test_valuation.Instrument::npv(option)
}

///|
test "partialtimebarrieroption.cpp::testAnalyticEngine" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let spot = @test_quotes.SimpleQuote::new(Some(100.0))
    let process = partial_time_test_process(today, spot, 0.1, 0.0, 0.25)
    let engine = AnalyticPartialTimeBarrierOptionEngine::new(process)
    let exercise = @test_valuation.EuropeanExercise::new(today.add_days(360))
    let cases = [
      (95.0, 90.0, 1, 0.0393),
      (95.0, 110.0, 1, 0.0000),
      (105.0, 90.0, 1, 9.8751),
      (105.0, 110.0, 1, 6.2303),
      (95.0, 90.0, 90, 6.2747),
      (95.0, 110.0, 90, 3.7352),
      (105.0, 90.0, 90, 15.6324),
      (105.0, 110.0, 90, 9.6812),
      (95.0, 90.0, 180, 10.3345),
      (95.0, 110.0, 180, 5.8712),
      (105.0, 90.0, 180, 19.2896),
      (105.0, 110.0, 180, 11.6055),
      (95.0, 90.0, 270, 13.4342),
      (95.0, 110.0, 270, 7.1270),
      (105.0, 90.0, 270, 22.0753),
      (105.0, 110.0, 270, 12.7342),
      (95.0, 90.0, 359, 16.8576),
      (95.0, 110.0, 359, 7.5763),
      (105.0, 90.0, 359, 25.1488),
      (105.0, 110.0, 359, 13.1376),
    ]
    for (underlying, strike, days, expected) in cases {
      spot.set_value(underlying)
      let actual = partial_time_option_value(
        engine,
        @test_instruments.DownOut,
        @test_options.EndB1,
        100.0,
        strike,
        @test_valuation.Call,
        today.add_days(days),
        exercise,
      )
      @testkit.assert_golden(actual, expected, atol=1.0e-4, rtol=0.0)
    }
  })
}

///|
test "partialtimebarrieroption.cpp::testAnalyticEnginePutOption" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let spot = @test_quotes.SimpleQuote::new(Some(100.0))
    let process = partial_time_test_process(today, spot, 0.1, 0.0, 0.25)
    let engine = AnalyticPartialTimeBarrierOptionEngine::new(process)
    let exercise = @test_valuation.EuropeanExercise::new(today.add_days(360))
    let cases = [
      (95.0, 90.0, 1, 1.5551),
      (95.0, 95.0, 1, 2.0589),
      (90.0, 95.0, 1, 4.4512),
      (99.0, 90.0, 1, 0.3404),
      (95.0, 90.0, 90, 2.4181),
      (95.0, 95.0, 90, 3.2257),
      (90.0, 95.0, 90, 5.0624),
      (99.0, 90.0, 90, 1.5992),
      (95.0, 90.0, 180, 3.0021),
      (95.0, 95.0, 180, 4.0617),
      (90.0, 95.0, 180, 5.7960),
      (99.0, 90.0, 180, 2.1903),
      (95.0, 90.0, 270, 3.4194),
      (95.0, 95.0, 270, 4.7362),
      (90.0, 95.0, 270, 6.4370),
      (99.0, 90.0, 270, 2.6025),
      (95.0, 90.0, 359, 3.5965),
      (95.0, 95.0, 359, 5.1865),
      (90.0, 95.0, 359, 6.8782),
      (99.0, 90.0, 359, 2.7759),
    ]
    for (underlying, strike, days, expected) in cases {
      spot.set_value(underlying)
      let actual = partial_time_option_value(
        engine,
        @test_instruments.UpOut,
        @test_options.EndB1,
        100.0,
        strike,
        @test_valuation.Put,
        today.add_days(days),
        exercise,
      )
      @testkit.assert_golden(actual, expected, atol=1.0e-4, rtol=0.0)
    }
  })
}

///|
test "partialtimebarrieroption.cpp::testPutCallSymmetry" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let spot = @test_quotes.SimpleQuote::new(Some(100.0))
    let call_process = partial_time_test_process(today, spot, 0.01, 0.0, 0.25)
    let put_process = partial_time_test_process(today, spot, 0.0, 0.01, 0.25)
    let call_engine = AnalyticPartialTimeBarrierOptionEngine::new(call_process)
    let put_engine = AnalyticPartialTimeBarrierOptionEngine::new(put_process)
    let exercise = @test_valuation.EuropeanExercise::new(today.add_days(360))
    let cases = [
      (
        105.2631,
        95.2380,
        @test_instruments.DownOut,
        95.0,
        105.0,
        1,
        @test_instruments.UpOut,
      ),
      (
        105.2631,
        95.2380,
        @test_instruments.DownOut,
        95.0,
        105.0,
        90,
        @test_instruments.UpOut,
      ),
      (
        105.2631,
        95.2380,
        @test_instruments.DownOut,
        95.0,
        105.0,
        180,
        @test_instruments.UpOut,
      ),
      (
        105.2631,
        95.2380,
        @test_instruments.DownOut,
        95.0,
        105.0,
        270,
        @test_instruments.UpOut,
      ),
      (
        105.2631,
        95.2380,
        @test_instruments.DownOut,
        95.0,
        105.0,
        359,
        @test_instruments.UpOut,
      ),
      (
        110.0,
        120.0,
        @test_instruments.UpOut,
        90.9090,
        83.3333,
        1,
        @test_instruments.DownOut,
      ),
      (
        110.0,
        120.0,
        @test_instruments.UpOut,
        90.9090,
        83.3333,
        90,
        @test_instruments.DownOut,
      ),
      (
        110.0,
        120.0,
        @test_instruments.UpOut,
        90.9090,
        83.3333,
        180,
        @test_instruments.DownOut,
      ),
      (
        110.0,
        120.0,
        @test_instruments.UpOut,
        90.9090,
        83.3333,
        270,
        @test_instruments.DownOut,
      ),
      (
        110.0,
        120.0,
        @test_instruments.UpOut,
        90.9090,
        83.3333,
        359,
        @test_instruments.DownOut,
      ),
    ]
    for
      (
        call_strike,
        call_barrier,
        call_type,
        put_strike,
        put_barrier,
        days,
        put_type,
      ) in cases {
      let cover_date = today.add_days(days)
      let put_value = partial_time_option_value(
        put_engine,
        put_type,
        @test_options.EndB1,
        put_barrier,
        put_strike,
        @test_valuation.Put,
        cover_date,
        exercise,
      )
      let call_value = partial_time_option_value(
        call_engine,
        call_type,
        @test_options.EndB1,
        call_barrier,
        call_strike,
        @test_valuation.Call,
        cover_date,
        exercise,
      )
      @testkit.assert_golden(
        put_value,
        put_strike / 100.0 * call_value,
        atol=1.0e-4,
        rtol=0.0,
      )
    }
  })
}
