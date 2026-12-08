// Ported from QuantLib v1.44 test-suite/softbarrieroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2025 William Day

///|
fn haug_yield_curve(
  today : @test_time.Date,
  quote : @test_quotes.SimpleQuote,
  dc : @test_time.DayCounter,
) -> @test_observe.Handle[&@test_yield.YieldTermStructure] raise {
  let handle : @test_observe.Handle[&@test_yield.YieldTermStructure] = @test_observe.Handle::new(curve => {
      @test_observe.Observable::node(curve)
    },
  )
  handle.link_to(
    Some(
      @test_yield.FlatForward::new(
        today,
        @test_quotes.quote_handle(quote),
        day_counter=dc,
      ),
    ),
  )
  handle
}

///|
fn haug_vol_curve(
  today : @test_time.Date,
  quote : @test_quotes.SimpleQuote,
  dc : @test_time.DayCounter,
) -> @test_observe.Handle[&@test_equityfx.BlackVolTermStructure] raise {
  let handle : @test_observe.Handle[&@test_equityfx.BlackVolTermStructure] = @test_observe.Handle::new(curve => {
      @test_observe.Observable::node(curve)
    },
  )
  handle.link_to(
    Some(
      @test_equityfx.BlackConstantVol::with_reference_date_quote(
        today,
        @test_time.Calendar::new(
          implementation=Some(@test_time.NullCalendar::new()),
        ),
        @test_quotes.quote_handle(quote),
        dc,
      ),
    ),
  )
  handle
}

///|
test "softbarrieroption.cpp::testSoftBarrierHaug" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2025, 8, 8)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.Actual360::new().to_day_counter()
    let spot = @test_quotes.SimpleQuote::new(Some(0.0))
    let q = @test_quotes.SimpleQuote::new(Some(0.0))
    let r = @test_quotes.SimpleQuote::new(Some(0.0))
    let sigma = @test_quotes.SimpleQuote::new(Some(0.0))
    let dividend = haug_yield_curve(today, q, dc)
    let risk_free = haug_yield_curve(today, r, dc)
    let volatility = haug_vol_curve(today, sigma, dc)
    // All source rows are down-and-out calls with S = X = 100,
    // upper barrier 95, dividend yield 0.05, risk-free rate 0.1.
    let cases = [
      (95.0, 0.5, 0.1, 3.8075),
      (90.0, 0.5, 0.1, 4.0175),
      (85.0, 0.5, 0.1, 4.0529),
      (80.0, 0.5, 0.1, 4.0648),
      (75.0, 0.5, 0.1, 4.0708),
      (70.0, 0.5, 0.1, 4.0744),
      (65.0, 0.5, 0.1, 4.0768),
      (60.0, 0.5, 0.1, 4.0785),
      (55.0, 0.5, 0.1, 4.0798),
      (50.0, 0.5, 0.1, 4.0808),
      (95.0, 0.5, 0.2, 4.5263),
      (90.0, 0.5, 0.2, 5.5615),
      (85.0, 0.5, 0.2, 6.0394),
      (80.0, 0.5, 0.2, 6.2594),
      (75.0, 0.5, 0.2, 6.3740),
      (70.0, 0.5, 0.2, 6.4429),
      (65.0, 0.5, 0.2, 6.4889),
      (60.0, 0.5, 0.2, 6.5217),
      (55.0, 0.5, 0.2, 6.5463),
      (50.0, 0.5, 0.2, 6.5654),
      (95.0, 0.5, 0.3, 4.7297),
      (90.0, 0.5, 0.3, 6.2595),
      (85.0, 0.5, 0.3, 7.2496),
      (80.0, 0.5, 0.3, 7.8567),
      (75.0, 0.5, 0.3, 8.2253),
      (70.0, 0.5, 0.3, 8.4578),
      (65.0, 0.5, 0.3, 8.6142),
      (60.0, 0.5, 0.3, 8.7260),
      (55.0, 0.5, 0.3, 8.8099),
      (50.0, 0.5, 0.3, 8.8751),
      (95.0, 1.0, 0.1, 5.4187),
      (90.0, 1.0, 0.1, 6.0758),
      (85.0, 1.0, 0.1, 6.2641),
      (80.0, 1.0, 0.1, 6.3336),
      (75.0, 1.0, 0.1, 6.3685),
      (70.0, 1.0, 0.1, 6.3894),
      (65.0, 1.0, 0.1, 6.4034),
      (60.0, 1.0, 0.1, 6.4133),
      (55.0, 1.0, 0.1, 6.4208),
      (50.0, 1.0, 0.1, 6.4266),
      (95.0, 1.0, 0.2, 5.3614),
      (90.0, 1.0, 0.2, 6.9776),
      (85.0, 1.0, 0.2, 7.9662),
      (80.0, 1.0, 0.2, 8.5432),
      (75.0, 1.0, 0.2, 8.8822),
      (70.0, 1.0, 0.2, 9.0931),
      (65.0, 1.0, 0.2, 9.2343),
      (60.0, 1.0, 0.2, 9.3353),
      (55.0, 1.0, 0.2, 9.4110),
      (50.0, 1.0, 0.2, 9.4698),
      (95.0, 1.0, 0.3, 5.2300),
      // QuantLib comments out (90.0, 1.0, 0.3, 7.2046).
      (85.0, 1.0, 0.3, 8.7092),
      (80.0, 1.0, 0.3, 9.8118),
      (75.0, 1.0, 0.3, 10.5964),
      (70.0, 1.0, 0.3, 11.1476),
      (65.0, 1.0, 0.3, 11.5384),
      (60.0, 1.0, 0.3, 11.8228),
      (55.0, 1.0, 0.3, 12.0369),
      (50.0, 1.0, 0.3, 12.2036),
    ]
    for (lower, t, v, expected) in cases {
      ignore(spot.set_value(100.0))
      ignore(q.set_value(0.05))
      ignore(r.set_value(0.1))
      ignore(sigma.set_value(v))
      let exercise = @test_valuation.EuropeanExercise::new(
        today.add_days((360.0 * t).to_int()),
      )
      let payoff = @test_instruments.PlainVanillaPayoff::new(
        @test_valuation.Call,
        100.0,
      )
      let process = @test_equity.GeneralizedBlackScholesProcess::new(
        @test_quotes.quote_handle(spot),
        dividend,
        risk_free,
        volatility,
      )
      let option = @test_options.SoftBarrierOption::new(
        @test_instruments.DownOut,
        lower,
        95.0,
        payoff,
        exercise,
      )
      option.set_pricing_engine(
        @barrier.AnalyticSoftBarrierEngine::new(process),
      )
      @testkit.assert_golden(
        @test_valuation.Instrument::npv(option),
        expected,
        atol=1.0e-4,
        rtol=0.0,
      )
    }
  })
}
