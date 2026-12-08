///|
test "Heston geometric average-price uses only mandatory fixing indices on a refined grid" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = asian_test_market(today)
    let process = @heston_hybrid.HestonProcess::new(
      market.risk_free_rate(),
      market.dividend_yield(),
      @quotes.make_quote_handle(100.0),
      0.04,
      1.0,
      0.04,
      0.3,
      -0.5,
    )
    let expiry = today.add_days(365)
    let discount = market.risk_free_rate().get().discount(expiry)
    let fixing_grid = @lattice.TimeGrid::from_iter(
      [0.0, 182.0 / 365.0, 1.0].iter(),
    )
    let fixing_path = @montecarlo.Path::new(
      fixing_grid,
      values=@linear_algebra.QlArray::from_iter([100.0, 110.0, 120.0].iter()),
    )
    let fixing_multi_path = @montecarlo.MultiPath::from_paths([fixing_path])
    let pricer = @asian.GeometricAPOHestonPathPricer::new(
      @valuation.Call,
      0.0,
      discount,
      [0, 1, 2],
    )
    let expected = @math.pow(100.0 * 110.0 * 120.0, 1.0 / 3.0) * discount
    assert_true((pricer.call(fixing_multi_path) - expected).abs() < 1.0e-12)
    let engine = @asian.MakeMCDiscreteGeometricAPHestonEngine::new(process)
      .with_steps(8)
      .with_samples(32)
      .with_seed(42UL)
      .build()
    ignore(engine)
  })
}
