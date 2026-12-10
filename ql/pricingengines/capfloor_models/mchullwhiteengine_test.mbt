///|
test "Hull White Monte Carlo retains samples and repeats the seeded calculation" {
  let today = @time.Date::new(2026, 1, 1)
  let model = @onefactor.HullWhite::new(model_test_curve(today))
  for bridge in [false, true] {
    for antithetic in [false, true] {
      let builder = @capfloor_models.MakeMCHullWhiteCapFloorEngine::new(model)
        .withBrownianBridge(enabled=bridge)
        .withAntitheticVariate(enabled=antithetic)
        .withSeed(42UL)
        .withMaxSamples(128)
      let engine = builder.withSamples(32).build()
      let core = @capfloor.CapFloorEngine::core(engine)
      set_model_test_arguments(core.get_arguments(), today)
      engine.calculate()
      assert_eq(
        @statistics.ConvergenceStatisticsBase::samples(
          engine.sample_accumulator(),
        ),
        32,
      )
      let initial = core.get_results().value.unwrap()
      assert_true(initial > 0.0)
      assert_true(core.get_results().error_estimate.unwrap() > 0.0)
      let continued = engine.value_with_samples(64)
      assert_eq(
        @statistics.ConvergenceStatisticsBase::samples(
          engine.sample_accumulator(),
        ),
        64,
      )
      let direct = builder.withSamples(64).build()
      let direct_core = @capfloor.CapFloorEngine::core(direct)
      set_model_test_arguments(direct_core.get_arguments(), today)
      direct.calculate()
      assert_eq(continued, direct_core.get_results().value.unwrap())
      assert_eq(engine.error_estimate(), direct.error_estimate())
      engine.calculate()
      assert_eq(
        @statistics.ConvergenceStatisticsBase::samples(
          engine.sample_accumulator(),
        ),
        32,
      )
      assert_eq(core.get_results().value.unwrap(), initial)
      engine.calculate_simulation(@base.null(), 64, 128)
      assert_eq(
        @statistics.ConvergenceStatisticsBase::samples(
          engine.sample_accumulator(),
        ),
        64,
      )
      assert_eq(engine.value_with_samples(64), continued)
    }
  }
}

///|
test "Hull White Monte Carlo supports custom statistics and low discrepancy" {
  let today = @time.Date::new(2026, 1, 1)
  let model = @onefactor.HullWhite::new(model_test_curve(today))
  let builder = @capfloor_models.MakeMCHullWhiteCapFloorEngine::with_policy(
    model,
    @montecarlo.SingleVariate::from_low_discrepancy(
      @randomnumbers.low_discrepancy(),
    ),
    @statistics.IncrementalStatistics::new,
  )
  assert_true(
    (Ok(builder.withAbsoluteTolerance(0.01)) catch { error => Err(error) })
    is Err(
      @base.QlError::Requirement(
        "chosen random generator policy does not allow an error estimate",
      ),
    ),
  )
  let engine = builder.withSamples(32).build()
  let core = @capfloor.CapFloorEngine::core(engine)
  set_model_test_arguments(core.get_arguments(), today)
  engine.calculate()
  assert_true(core.get_results().value.unwrap() > 0.0)
  assert_eq(core.get_results().error_estimate, None)
  assert_eq(
    @statistics.ConvergenceStatisticsBase::samples(engine.sample_accumulator()),
    32,
  )
  let continued = engine.value_with_samples(64)
  let direct = builder.withSamples(64).build()
  set_model_test_arguments(
    @capfloor.CapFloorEngine::core(direct).get_arguments(),
    today,
  )
  direct.calculate()
  assert_eq(
    continued,
    @capfloor.CapFloorEngine::core(direct).get_results().value.unwrap(),
  )
}

///|
test "Hull White Monte Carlo builder enforces sampling mode and tolerance" {
  let today = @time.Date::new(2026, 1, 1)
  let model = @onefactor.HullWhite::new(model_test_curve(today))
  let fixed = @capfloor_models.MakeMCHullWhiteCapFloorEngine::new(model).withSamples(
    32,
  )
  assert_true(
    (Ok(fixed.withAbsoluteTolerance(0.01)) catch { error => Err(error) })
    is Err(@base.QlError::Requirement("number of samples already set")),
  )
  let adaptive = @capfloor_models.MakeMCHullWhiteCapFloorEngine::new(model)
    .withAbsoluteTolerance(10.0)
    .withMaxSamples(2048)
    .withSeed(5UL)
  assert_true(
    (Ok(adaptive.withSamples(32)) catch { error => Err(error) })
    is Err(@base.QlError::Requirement("tolerance already set")),
  )
  let engine = adaptive.build()
  set_model_test_arguments(
    @capfloor.CapFloorEngine::core(engine).get_arguments(),
    today,
  )
  engine.calculate()
  assert_true(engine.error_estimate() < 10.0)
  let samples = @statistics.ConvergenceStatisticsBase::samples(
    engine.sample_accumulator(),
  )
  assert_true(samples >= 1023 && samples <= 2048)
  assert_true(engine.value(10.0, max_samples=2048) > 0.0)
}

///|
test "Hull White path pricer copies arguments and indexes past current future caplets" {
  let today = @time.Date::new(2026, 1, 1)
  let curve = model_test_curve(today)
  let model = @onefactor.HullWhite::new(curve)
  let arguments = @capfloor.CapFloorArguments::new()
  let fixing_times = [-367.0 / 365.0, -184.0 / 365.0, 180.0 / 365.0]
  let start_times = [-1.0, -182.0 / 365.0, 182.0 / 365.0]
  let end_times = [-182.0 / 365.0, 182.0 / 365.0, 1.0]
  arguments.fixing_dates = [
    today.add_days(-367),
    today.add_days(-184),
    today.add_days(180),
  ]
  arguments.start_dates = [
    today.add_days(-365),
    today.add_days(-182),
    today.add_days(182),
  ]
  arguments.end_dates = [
    today.add_days(-182),
    today.add_days(182),
    today.add_days(365),
  ]
  arguments.accrual_times = [0.5, 0.5, 0.5]
  arguments.gearings = [1.5, 1.5, 1.5]
  arguments.nominals = [1000.0, 1000.0, 1000.0]
  arguments.forwards = [0.03, 0.03, 0.03]
  let grid = @lattice.TimeGrid::from_iter([0.0, 180.0 / 365.0, 1.0].iter())
  let path = @montecarlo.Path::new(grid)
  path.set(0, 0.03)
  path.set(1, 0.04)
  path.set(2, 0.05)
  for type_ in [@capfloor.Cap, @capfloor.Floor, @capfloor.Collar] {
    arguments.type_ = Some(type_)
    arguments.cap_rates = [0.02, 0.02, 0.02]
    arguments.floor_rates = [0.06, 0.06, 0.06]
    let pricer = @capfloor_models.HullWhiteCapFloorPricer::new(
      arguments, model, 1.0,
    )
    let strike = if type_ == @capfloor.Cap { 0.02 } else { 0.06 }
    let mut expected = 0.0
    for i in 1..<3 {
      let rate = if i == 1 {
        0.03
      } else {
        let factors = @linear_algebra.QlArray::new(1, fill=0.04)
        let d1 = @models.AffineModel::discount_bond(
          model,
          fixing_times[i],
          start_times[i],
          factors,
        )
        let d2 = @models.AffineModel::discount_bond(
          model,
          fixing_times[i],
          end_times[i],
          factors,
        )
        (d1 / d2 - 1.0) / 0.5
      }
      let payoff = if type_ == @capfloor.Cap {
        (rate - strike).max(0.0)
      } else {
        (strike - rate).max(0.0)
      }
      let factors = @linear_algebra.QlArray::new(
        1,
        fill=if i == 1 { 0.04 } else { 0.05 },
      )
      let accrual_factor = 1.0 /
        @models.AffineModel::discount_bond(model, end_times[i], 1.0, factors)
      expected += payoff * 0.5 * 1.5 * 1000.0 * accrual_factor
    }
    expected *= @yield.YieldTermStructure::discount_time(curve.get(), 1.0)
    assert_true((pricer.operator(path) - expected).abs() < 1.0e-12)
    arguments.nominals[1] = 1.0
    arguments.cap_rates[2] = 10.0
    arguments.floor_rates[2] = -10.0
    arguments.forwards[1] = -1.0
    assert_true((pricer.operator(path) - expected).abs() < 1.0e-12)
    arguments.nominals[1] = 1000.0
    arguments.forwards[1] = 0.03
  }
}
