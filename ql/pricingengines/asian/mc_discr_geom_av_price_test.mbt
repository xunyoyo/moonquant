///|
test "geometric average-price accepts fixed samples with a low-discrepancy policy" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = asian_test_market(today)
    let builder = @asian.MakeMCDiscreteGeometricAPEngine::with_policy(
      process,
      @montecarlo.SingleVariate::from_low_discrepancy(
        @randomnumbers.low_discrepancy(),
      ),
      @statistics.GeneralStatistics::new,
    )
    let result = Ok(builder.with_absolute_tolerance(0.1)) catch {
      error => Err(error)
    }
    assert_true(result is Err(@base.QlError::Requirement(_)))
    let engine = builder.with_samples(32).build()
    ignore(engine)
  })
}
