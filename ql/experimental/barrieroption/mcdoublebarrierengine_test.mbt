///|
test "double barrier path discounts a knock-out rebate at the first hit" {
  let grid = @lattice.TimeGrid::new(1.0, 3)
  let path = @montecarlo.Path::new(
    grid,
    values=@linear_algebra.QlArray::from_iter(
      [100.0, 130.0, 75.0, 110.0].iter(),
    ),
  )
  let discounts = [1.0, 0.98, 0.95, 0.90]
  let knock_out = @barrieroption.DoubleBarrierPathPricer::new(
    @instruments.KnockOut,
    80.0,
    130.0,
    5.0,
    @valuation.Call,
    100.0,
    discounts,
  )
  let knock_in = @barrieroption.DoubleBarrierPathPricer::new(
    @instruments.KnockIn,
    80.0,
    130.0,
    5.0,
    @valuation.Call,
    100.0,
    discounts,
  )
  @testkit.assert_golden(knock_out.operator(path), 4.9, atol=1.0e-12, rtol=0.0)
  assert_eq(knock_in.operator(path), 9.0)
  path[1] = 120.0
  path[2] = 90.0
  assert_eq(knock_out.operator(path), 9.0)
  assert_eq(knock_in.operator(path), 4.5)
}

///|
test "Monte Carlo double barrier engine binds to an option and records sampling error" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = double_barrier_test_process(today, 100.0, 0.01, 0.05)
    let option = @options.DoubleBarrierOption::new(
      @instruments.KnockOut,
      80.0,
      140.0,
      0.0,
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(today.add_days(365)),
    )
    let engine = @barrieroption.MakeMCDoubleBarrierEngine::new(process)
      .with_steps(8)
      .with_seed(42)
      .with_antithetic_variate()
      .with_brownian_bridge()
      .with_samples(256)
      .operator()
    option.set_pricing_engine(engine)
    let value = @valuation.Instrument::npv(option)
    assert_true(value > 0.0)
    assert_true(@valuation.Instrument::error_estimate(option) > 0.0)
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(
        engine.sample_accumulator(),
      ),
      256,
    )
    let continued = engine.value_with_samples(384)
    assert_eq(
      @statistics.ConvergenceStatisticsBase::samples(
        engine.sample_accumulator(),
      ),
      384,
    )
    engine.calculate_mc(@base.null(), 384, @base.null())
    let fresh = engine.sample_accumulator()
    assert_eq(@statistics.ConvergenceStatisticsBase::samples(fresh), 384)
    assert_eq(@statistics.ConvergenceStatisticsBase::mean(fresh), continued)
  })
}

///|
test "direct double barrier simulation reports missing path inputs" {
  let today = @time.Date::new(2026, 1, 1)
  let process = double_barrier_test_process(today, 100.0, 0.01, 0.05)
  let engine = @barrieroption.MakeMCDoubleBarrierEngine::new(process)
    .with_steps(2)
    .with_seed(42)
    .operator()
  let arguments = @options.DoubleBarrierOptionEngine::core(engine).get_arguments()
  let missing_exercise = Ok(engine.calculate_mc(@base.null(), 2, @base.null())) catch {
    error => Err(error)
  }
  assert_true(
    missing_exercise is Err(@base.QlError::Requirement("no exercise given")),
  )
  arguments.exercise = Some(
    @valuation.EuropeanExercise::new(today.add_days(365)),
  )
  let missing_payoff = Ok(engine.calculate_mc(@base.null(), 2, @base.null())) catch {
    error => Err(error)
  }
  assert_true(
    missing_payoff is Err(@base.QlError::Requirement("non-plain payoff given")),
  )
  arguments.payoff = Some(
    @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
  )
  let missing_barrier_type = Ok(
    engine.calculate_mc(@base.null(), 2, @base.null()),
  ) catch {
    error => Err(error)
  }
  assert_true(
    missing_barrier_type
    is Err(@base.QlError::Requirement("Invalid barrier type")),
  )
}
