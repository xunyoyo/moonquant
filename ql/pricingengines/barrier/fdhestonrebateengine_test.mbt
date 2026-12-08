// Ported from QuantLib v1.44 ql/pricingengines/barrier/fdhestonrebateengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008, 2009 Ralph Schreyer
// Copyright (C) 2008, 2009 Klaus Spanderen

///|
test "Heston rebate engine reports value and Greeks for an upper boundary" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2025, 8, 8)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.Actual360::new().to_day_counter()
    let q = @test_quotes.SimpleQuote::new(Some(0.0))
    let r = @test_quotes.SimpleQuote::new(Some(0.05))
    let dividend = haug_yield_curve(today, q, dc)
    let risk_free = haug_yield_curve(today, r, dc)
    let process = @test_heston.HestonProcess::new(
      risk_free,
      dividend,
      @test_quotes.make_quote_handle(100.0),
      0.04,
      1.5,
      0.04,
      0.3,
      -0.5,
    )
    let model = @test_equity_models.HestonModel::new(process)
    let engine = @barrier.FdHestonRebateEngine::new(
      model,
      t_grid=30,
      x_grid=50,
      v_grid=20,
    )
    let option = rebate_test_option(today, @test_instruments.UpIn, 105.0)
    option.set_pricing_engine(engine)
    let value = @test_valuation.Instrument::npv(option)
    assert_true(value > 4.8765 && value < 5.0)
    assert_true(option.option.delta() > 0.0)
    assert_true(option.option.gamma() > 0.0)
    assert_true(option.option.theta() > 0.0)
  })
}
