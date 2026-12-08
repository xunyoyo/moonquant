///|
fn mc_asian_test_process(
  today : @time.Date,
) -> @processes.StochasticProcess1DView raise @base.QlError {
  let process : &@processes.StochasticProcess1D = asian_test_market(today)
  process.stochastic_process_1d_as_process()
}

///|
test "Monte Carlo Asian publishes its full and mandatory time grids" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_days(365)
    let process = mc_asian_test_process(today)
    let mut regular_paths = 0
    let mut antithetic_paths = 0
    let engine = @asian.MCDiscreteAveragingAsianEngineBase::new(
      process,
      brownian_bridge=true,
      antithetic_variate=true,
      control_variate=false,
      required_samples=32,
      required_tolerance=@base.null(),
      max_samples=@base.null(),
      seed=42UL,
      time_steps=8,
      time_steps_per_year=365,
      include_exercise_date=true,
      time_grid_override=arguments => {
        if arguments.fixing_dates.is_empty() {
          @lattice.TimeGrid::from_iter([1.0].iter())
        } else {
          @lattice.TimeGrid::from_iter([182.0 / 365.0, 0.75, 1.0].iter())
        }
      },
      allows_error_estimate=true,
      make_sequence_generator=(dimension, seed) => {
        assert_true(dimension == 3 || dimension == 1)
        assert_eq(seed, 42UL)
      },
      make_path_source=(_process, grid, _generator, bridge) => {
        assert_true(bridge)
        assert_true(grid.size() == 4 || grid.size() == 2)
        let mut path = 0.0
        @montecarlo.McPathSource::new(
          next=fn() {
            regular_paths += 1
            path += 1.0
            @randomnumbers.Sample::new(path, 1.0)
          },
          antithetic=fn() {
            antithetic_paths += 1
            @randomnumbers.Sample::new(0.0, 1.0)
          },
        )
      },
      path_pricer=(arguments, _grid) => {
        if arguments.fixing_dates.is_empty() {
          let average = arguments.running_accumulator.unwrap() /
            arguments.past_fixings.unwrap().to_double()
          let payoff = @valuation.Payoff::evaluate(
            arguments.payoff.unwrap(),
            average,
          )
          fn(_path : Double) { payoff }
        } else {
          fn(path : Double) { path }
        }
      },
      new_statistics=@statistics.GeneralStatistics::new,
    )
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let option = @options.DiscreteAveragingAsianOption::new(
      @instruments.Arithmetic,
      0.0,
      0,
      [today.sub_days(2), today.add_days(182)],
      payoff,
      exercise,
    )
    option.set_pricing_engine(engine)
    let core = @options.DiscreteAveragingAsianOptionEngine::core(engine)
    option.setup_arguments(core.get_arguments())
    engine.calculate(@base.null(), 80, @base.null())
    let direct_mean = engine.sample_accumulator().mean()
    assert_eq(engine.sample_accumulator().samples(), 80)
    let results = core.get_results().instrument_results
    assert_eq(results.value, None)
    assert_eq(results.error_estimate, None)
    assert_true(results.additional_results.is_empty())
    regular_paths = 0
    antithetic_paths = 0
    assert_eq(@valuation.Instrument::npv(option), 8.25)
    assert_true(@valuation.Instrument::error_estimate(option) > 0.0)
    assert_eq(regular_paths, 32)
    assert_eq(antithetic_paths, 32)
    let grid = engine.time_grid()
    assert_eq(grid.size(), 4)
    assert_eq(grid.mandatory_times(), [182.0 / 365.0, 0.75, 1.0])
    guard @valuation.Instrument::result(option, "TimeGrid")
      is @valuation.Vector(times) else {
      fail("expected all time grid points")
    }
    guard @valuation.Instrument::result(option, "TimeGridMandatoryTimes")
      is @valuation.Vector(mandatory) else {
      fail("expected mandatory times")
    }
    assert_eq(times, grid.iter().collect())
    assert_eq(mandatory, grid.mandatory_times())
    assert_eq(engine.simulation().sampleAccumulator().samples(), 32)

    assert_eq(engine.value_with_samples(64), 16.25)
    assert_eq(engine.sample_accumulator().samples(), 64)
    assert_eq(regular_paths, 64)
    assert_eq(antithetic_paths, 64)
    assert_eq(engine.value_with_samples(80), direct_mean)
    assert_eq(engine.sample_accumulator().samples(), 80)
    assert_eq(
      @options.DiscreteAveragingAsianOptionEngine::core(engine).get_results().instrument_results.value,
      Some(8.25),
    )

    let fixed = @options.DiscreteAveragingAsianOption::new(
      @instruments.Arithmetic,
      110.0,
      1,
      [],
      payoff,
      exercise,
    )
    fixed.set_pricing_engine(engine)
    fixed.setup_arguments(
      @options.DiscreteAveragingAsianOptionEngine::core(engine).get_arguments(),
    )
    ignore(engine.path_generator())
    assert_eq(engine.time_grid().mandatory_times(), [1.0])
    assert_eq(@valuation.Instrument::npv(fixed), 10.0)
    guard @valuation.Instrument::result(fixed, "TimeGrid")
      is @valuation.Vector(fixed_grid) else {
      fail("expected all time grid points")
    }
    assert_eq(fixed_grid, [0.0, 1.0])
  })
}

///|
test "Monte Carlo Asian copies control arguments and clamps negative adjusted values" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = asian_test_market(today)
    let process : &@processes.StochasticProcess1D = market
    let control = @asian.AnalyticDiscreteGeometricAveragePriceAsianEngine::new(
      market,
    )
    let control_paths : Array[Double] = []
    let control_pricer_strikes : Array[Double] = []
    let engine = @asian.MCDiscreteAveragingAsianEngineBase::new(
      process.stochastic_process_1d_as_process(),
      brownian_bridge=false,
      antithetic_variate=false,
      control_variate=true,
      required_samples=2,
      required_tolerance=@base.null(),
      max_samples=@base.null(),
      seed=1UL,
      time_steps_per_year=4,
      allows_error_estimate=false,
      make_sequence_generator=(_dimension, _seed) => (),
      make_path_source=(_process, _grid, _generator, _bridge) => {
        @montecarlo.McPathSource::new(
          next=fn() { @randomnumbers.Sample::new(0.0, 1.0) },
          antithetic=fn() { @randomnumbers.Sample::new(0.0, 1.0) },
        )
      },
      path_pricer=(_arguments, _grid) => fn(path : Double) { path },
      new_statistics=@statistics.GeneralStatistics::new,
      control_pricing_engine=fn() { Some(control) },
      control_path_pricer=(arguments, grid) => {
        assert_eq(grid().mandatory_times(), [182.0 / 365.0])
        let strike = arguments.payoff.unwrap().strike()
        control_pricer_strikes.push(strike)
        fn(path : Double) {
          control_paths.push(path)
          strike + path
        }
      },
      control_path_source=fn() {
        let mut path = 0.0
        @montecarlo.McPathSource::new(
          next=fn() {
            path += 1.0
            @randomnumbers.Sample::new(path, 1.0)
          },
          antithetic=fn() { @randomnumbers.Sample::new(path, 1.0) },
        )
      },
    )
    let fixing_dates = [today.add_days(182)]
    let option = @options.DiscreteAveragingAsianOption::new(
      @instruments.Arithmetic,
      210.0,
      2,
      fixing_dates,
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(today.add_days(365)),
    )
    option.set_pricing_engine(engine)
    assert_eq(@valuation.Instrument::npv(option), 0.0)
    let control_core = @options.DiscreteAveragingAsianOptionEngine::core(
      control,
    )
    let arguments = control_core.get_arguments()
    assert_true(arguments.average_type == Some(@instruments.Arithmetic))
    assert_eq(arguments.running_accumulator, Some(210.0))
    assert_eq(arguments.past_fixings, Some(2))
    assert_eq(arguments.fixing_dates, fixing_dates)
    let first_control_value = control_core.get_results().instrument_results.value.unwrap()
    let results = @options.DiscreteAveragingAsianOptionEngine::core(engine).get_results()
    assert_eq(results.instrument_results.error_estimate, None)
    assert_eq(engine.time_grid().size(), 5)

    let updated_option = @options.DiscreteAveragingAsianOption::new(
      @instruments.Arithmetic,
      210.0,
      2,
      fixing_dates,
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 120.0),
      @valuation.EuropeanExercise::new(today.add_days(365)),
    )
    updated_option.setup_arguments(
      @options.DiscreteAveragingAsianOptionEngine::core(engine).get_arguments(),
    )
    engine.calculate(@base.null(), 4, @base.null())
    assert_eq(control_paths, [1.0, 2.0, 1.0, 2.0, 3.0, 4.0])
    assert_eq(control_pricer_strikes, [100.0, 120.0])
    let updated_control_value = control_core.get_results().instrument_results.value.unwrap()
    assert_true(updated_control_value < first_control_value)
    assert_eq(engine.sample_accumulator().samples(), 4)
    assert_true(
      (engine.sample_accumulator().mean() - (updated_control_value - 122.5)).abs() <
      1.0e-12,
    )
    engine.simulation().calculate(@base.null(), 2, @base.null())
    assert_eq(control_paths, [1.0, 2.0, 1.0, 2.0, 3.0, 4.0, 1.0, 2.0])
    assert_eq(engine.sample_accumulator().samples(), 2)
    assert_eq(results.instrument_results.value, Some(0.0))
  })
}

///|
test "Monte Carlo Asian retains a failed run and supports direct initialization" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = mc_asian_test_process(today)
    let mut path_number = 0
    let engine = @asian.MCDiscreteAveragingAsianEngineBase::new(
      process,
      brownian_bridge=false,
      antithetic_variate=false,
      control_variate=false,
      required_samples=@base.null(),
      required_tolerance=@base.null(),
      max_samples=@base.null(),
      seed=19UL,
      allows_error_estimate=true,
      make_sequence_generator=(_dimension, seed) => assert_eq(seed, 19UL),
      make_path_source=(_process, _grid, _generator, _bridge) => {
        let mut local_path_number = 0
        @montecarlo.McPathSource::new(
          next=fn() {
            path_number += 1
            local_path_number += 1
            @randomnumbers.Sample::new(local_path_number.to_double(), 1.0)
          },
          antithetic=fn() { @randomnumbers.Sample::new(0.0, 1.0) },
        )
      },
      path_pricer=(arguments, _grid) => {
        let strike = arguments.payoff.unwrap().strike()
        fn(path : Double) { path + strike }
      },
      new_statistics=@statistics.GeneralStatistics::new,
    )
    let option = @options.DiscreteAveragingAsianOption::new(
      @instruments.Arithmetic,
      0.0,
      0,
      [today.add_days(182)],
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(today.add_days(365)),
    )
    let core = @options.DiscreteAveragingAsianOptionEngine::core(engine)
    option.setup_arguments(core.get_arguments())
    let simulation = engine.simulation()

    let failed = Ok(engine.calculate(1.0e-30, @base.null(), 1023)) catch {
      error => Err(error)
    }
    assert_true(failed is Err(_))
    assert_eq(engine.sample_accumulator().samples(), 1023)
    assert_eq(engine.sample_accumulator().mean(), 612.0)

    let updated_option = @options.DiscreteAveragingAsianOption::new(
      @instruments.Arithmetic,
      0.0,
      0,
      [today.add_days(182)],
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 110.0),
      @valuation.EuropeanExercise::new(today.add_days(365)),
    )
    updated_option.setup_arguments(core.get_arguments())
    engine.calculate(20.0, @base.null(), @base.null())
    assert_eq(engine.sample_accumulator().samples(), 1023)
    assert_eq(engine.sample_accumulator().mean(), 622.0)
    assert_eq(path_number, 2046)

    option.setup_arguments(core.get_arguments())
    let capped = Ok(engine.calculate(1.0e-30, @base.null(), 1023)) catch {
      error => Err(error)
    }
    assert_true(capped is Err(_))
    assert_eq(engine.sample_accumulator().samples(), 1023)
    assert_eq(engine.sample_accumulator().mean(), 612.0)
    assert_eq(path_number, 3069)

    simulation.calculate(@base.null(), 64, @base.null())
    assert_eq(simulation.sampleAccumulator().mean(), 132.5)
    updated_option.setup_arguments(core.get_arguments())
    engine.calculate(@base.null(), 64, @base.null())
    assert_eq(engine.sample_accumulator().samples(), 64)
    assert_eq(engine.sample_accumulator().mean(), 142.5)
    engine.calculate(@base.null(), 32, @base.null())
    assert_eq(engine.sample_accumulator().samples(), 32)
    assert_eq(engine.sample_accumulator().mean(), 126.5)
    assert_eq(path_number, 3229)
    assert_eq(core.get_results().instrument_results.value, None)
    assert_eq(core.get_results().instrument_results.error_estimate, None)
    assert_true(
      core.get_results().instrument_results.additional_results.is_empty(),
    )
  })
}
