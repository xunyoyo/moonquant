// Ported from QuantLib v1.44 ql/pricingengines/barrier/fdblackscholesrebateengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008, 2009 Ralph Schreyer
// Copyright (C) 2008, 2009 Klaus Spanderen

///|
fn rebate_test_option(
  today : @test_time.Date,
  barrier_type : @test_instruments.Barrier,
  barrier : Double,
) -> @test_options.BarrierOption raise {
  @test_options.BarrierOption::new(
    barrier_type,
    barrier,
    5.0,
    @test_instruments.PlainVanillaPayoff::new(@test_valuation.Call, 100.0),
    @test_valuation.EuropeanExercise::new(today.add_days(180)),
  )
}

///|
test "Black-Scholes rebate engine reports value and Greeks for a lower boundary" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2025, 8, 8)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.Actual360::new().to_day_counter()
    let q = @test_quotes.SimpleQuote::new(Some(0.0))
    let r = @test_quotes.SimpleQuote::new(Some(0.05))
    let v = @test_quotes.SimpleQuote::new(Some(0.2))
    let process = @test_equity.GeneralizedBlackScholesProcess::new(
      @test_quotes.make_quote_handle(100.0),
      haug_yield_curve(today, q, dc),
      haug_yield_curve(today, r, dc),
      haug_vol_curve(today, v, dc),
    )
    let engine = @barrier.FdBlackScholesRebateEngine::new(
      process,
      t_grid=30,
      x_grid=50,
    )
    let option = rebate_test_option(today, @test_instruments.DownOut, 95.0)
    option.set_pricing_engine(engine)
    let value = @test_valuation.Instrument::npv(option)
    assert_true(value > 4.8765 && value < 5.0)
    assert_true(option.option.delta() < 0.0)
    assert_true(option.option.gamma() > 0.0)
    assert_true(option.option.theta() > 0.0)
  })
}
