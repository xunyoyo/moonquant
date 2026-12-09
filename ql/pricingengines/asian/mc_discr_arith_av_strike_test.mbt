///|
test "arithmetic average-strike prices the exercise spot after the last fixing" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = asian_test_market(today)
    let expiry = today.add_days(365)
    let grid = @lattice.TimeGrid::from_iter([0.0, 182.0 / 365.0, 1.0].iter())
    let path = @montecarlo.Path::new(
      grid,
      values=@linear_algebra.QlArray::from_iter([100.0, 120.0, 130.0].iter()),
    )
    let pricer = @asian.ArithmeticASOPathPricer::new(
      @valuation.Call,
      process.risk_free_rate().get().discount(expiry),
      running_sum=125.0,
      past_fixings=1,
      fixing_count=2,
    )
    assert_true(
      (pricer.call(path) -
      15.0 * process.risk_free_rate().get().discount(expiry)).abs() <
      1.0e-12,
    )
  })
}
