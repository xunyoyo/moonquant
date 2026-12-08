///|
fn mc_test_process(
  today : @time.Date,
) -> @equity.GeneralizedBlackScholesProcess raise {
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.05, day_counter)),
  )
  let dividends : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividends.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.0, day_counter)),
  )
  let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(vol => {
      @observe.Observable::node(vol)
    },
  )
  volatility.link_to(
    Some(@equityfx.BlackConstantVol::new(today, calendar, 0.2, day_counter)),
  )
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.make_quote_handle(100.0),
    dividends,
    risk_free,
    volatility,
  )
}

///|
test "control variate value prices copied option arguments" {
  let today = @time.Date::new(2026, 1, 1)
  let process = mc_test_process(today)
  let control_engine = @vanilla_american_approx.BaroneAdesiWhaleyApproximationEngine::new(
    process,
  )
  let payoff = @instruments.PlainVanillaPayoff::new(Put, 100.0)
  let exercise = @valuation.AmericanExercise::new(today, today.add_days(180))
  let arguments = @valuation.OptionArguments::new(payoff~, exercise~)
  let core = @instruments.OneAssetOptionEngine::core(control_engine)
  let control_arguments = core.get_arguments()
  control_arguments.set_payoff(Some(payoff))
  control_arguments.set_exercise(Some(exercise))
  @valuation.AbstractPricingEngine::calculate(control_engine)
  let results = core.get_results().instrument_results
  let expected = results.value.unwrap()
  assert_true(expected > 0.0)
  control_arguments.set_payoff(None)
  control_arguments.set_exercise(None)
  @valuation.AbstractPricingEngine::reset(control_engine)
  let actual = @vanilla_mc.MCVanillaEngineBase::control_variate_value(
    arguments,
    Some(control_engine),
  )
  assert_eq(actual, expected)
  let process_1d : &@processes.StochasticProcess1D = process
  let configuration = mc_test_configuration(
    process_1d.stochastic_process_1d_as_process(),
    control_variate=true,
  )
  let hooks : @vanilla_mc.MCVanillaEngineHooks[
    Double,
    @valuation.OptionArguments,
    @statistics.GeneralStatistics,
  ] = mc_test_hooks(
    get_exercise=arguments => arguments.exercise.unwrap(),
    path_pricer=_ => path => path * 2.0,
    time_grid=_ => {
      assert_eq(results.value, Some(expected))
      @lattice.TimeGrid::from_iter([0.2, 0.5, 1.0].iter())
    },
    control_pricing_engine=_ => Some(control_engine),
    control_path_pricer=_ => path => path,
    allows_error_estimate=true,
  )
  let engine = @vanilla_mc.MCVanillaEngineState::for_vanilla_option(
    configuration,
    @valuation.GenericEngine::new(
      arguments,
      @instruments.OneAssetOptionResults::new(),
    ),
    hooks,
  )
  control_arguments.set_payoff(None)
  control_arguments.set_exercise(None)
  @valuation.AbstractPricingEngine::reset(control_engine)
  @valuation.AbstractPricingEngine::calculate(engine)
  let mc_results = engine.core.get_results().instrument_results
  assert_true((mc_results.value.unwrap() - (expected + 3.0)).abs() < 1.0e-12)
  assert_eq(mc_results.error_estimate, Some(1.0))
}

///|
priv struct UnrelatedPricingEngine {
  node : @observe.Node
}

///|
impl @observe.Observable for UnrelatedPricingEngine with fn node(self) {
  self.node
}

///|
impl @valuation.AbstractPricingEngine for UnrelatedPricingEngine with fn reset(
  _,
) {
  ()
}

///|
impl @valuation.AbstractPricingEngine for UnrelatedPricingEngine with fn calculate(
  _,
) raise {
  fail("the unrelated engine must not calculate")
}

///|
test "control variate rejects inconsistent engine arguments" {
  let engine : UnrelatedPricingEngine = { node: @observe.Node::new(), }
  try {
    let _ = @vanilla_mc.MCVanillaEngineBase::control_variate_value(
      @valuation.OptionArguments::new(),
      Some(engine),
    )
    fail("expected a requirement error")
  } catch {
    @base.QlError::Requirement(message) =>
      assert_eq(message, "engine is using inconsistent arguments")
    error => raise error
  }
}

///|
test "control variate requires a control pricing engine" {
  try {
    let _ = @vanilla_mc.MCVanillaEngineBase::control_variate_value(
      @valuation.OptionArguments::new(),
      None,
    )
    fail("expected a requirement error")
  } catch {
    @base.QlError::Requirement(message) =>
      assert_eq(
        message, "engine does not provide control variation pricing engine",
      )
    error => raise error
  }
}

///|
fn mc_test_configuration(
  process : &@processes.StochasticProcess,
  control_variate~ : Bool,
  samples~ : Int32 = 2,
) -> @vanilla_mc.MCVanillaEngineBase raise {
  @vanilla_mc.MCVanillaEngineBase::new(
    process,
    8,
    @base.null(),
    true,
    false,
    control_variate,
    samples,
    @base.null(),
    @base.null(),
    17UL,
  )
}

///|
fn mc_test_paths(
  first : Double,
  second : Double,
) -> @montecarlo.McPathSource[Double] {
  let mut next_value = first
  @montecarlo.McPathSource::new(
    next=() => {
      let sample = @randomnumbers.Sample::new(next_value, 1.0)
      next_value = second
      sample
    },
    antithetic=() => fail("unexpected antithetic path"),
  )
}

///|
fn[Arguments] mc_test_hooks(
  get_exercise~ : (Arguments) -> &@valuation.Exercise raise,
  path_pricer~ : (Arguments) -> ((Double) -> Double raise) raise,
  time_grid? : (Arguments) -> @lattice.TimeGrid raise,
  path_source? : (Arguments) -> @montecarlo.McPathSource[Double] raise,
  control_pricing_engine? : (Arguments) -> &@valuation.AbstractPricingEngine?,
  control_value? : (Arguments) -> Double raise,
  control_path_pricer? : (Arguments) -> ((Double) -> Double raise) raise,
  control_path_source? : (Arguments) -> @montecarlo.McPathSource[Double] raise,
  allows_error_estimate~ : Bool = false,
) -> @vanilla_mc.MCVanillaEngineHooks[
  Double,
  Arguments,
  @statistics.GeneralStatistics,
] {
  {
    get_exercise,
    time_grid,
    make_path_source: (dimensions, seed, process, grid, brownian_bridge) => {
      assert_eq(dimensions, process.factors() * 3)
      assert_eq(seed, 17UL)
      assert_true(brownian_bridge)
      assert_eq(grid.size(), 4)
      assert_eq(grid.get(1), 0.2)
      assert_eq(grid.get(2), 0.5)
      mc_test_paths(2.0, 4.0)
    },
    path_source,
    path_pricer,
    new_statistics: @statistics.GeneralStatistics::new,
    samples: @statistics.GeneralStatistics::samples,
    mean: @statistics.GeneralStatistics::mean,
    error_estimate: stats => stats.error_estimate(),
    accumulate: (stats, value, weight) => stats.add(value, weight~),
    allows_error_estimate,
    control_pricing_engine,
    control_value,
    control_path_pricer,
    control_path_source,
  }
}

///|
priv struct MargrabeMcTestEngine {
  state : @vanilla_mc.MCVanillaEngineState[
    Double,
    @options.MargrabeOptionArguments,
    @options.MargrabeOptionResults,
    @statistics.GeneralStatistics,
  ]
}

///|
impl @observe.Observable for MargrabeMcTestEngine with fn node(self) {
  @observe.Observable::node(self.state)
}

///|
impl @valuation.AbstractPricingEngine for MargrabeMcTestEngine with fn reset(
  self,
) {
  @valuation.AbstractPricingEngine::reset(self.state)
}

///|
impl @valuation.AbstractPricingEngine for MargrabeMcTestEngine with fn calculate(
  self,
) raise {
  @vanilla_mc.MCVanillaEngine::calculate_mc(self)
}

///|
impl @vanilla_mc.MCVanillaEngine for MargrabeMcTestEngine with fn mc_engine(
  self,
) {
  self.state
}

///|
impl @options.MargrabeOptionEngine for MargrabeMcTestEngine with fn core(self) {
  self.state.core
}

///|
test "specialized instrument uses its Monte Carlo hooks through calculate" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_days(180)
    let process_1d : &@processes.StochasticProcess1D = mc_test_process(today)
    let configuration = mc_test_configuration(
      process_1d.stochastic_process_1d_as_process(),
      control_variate=true,
    )
    let core = @valuation.GenericEngine::new(
      @options.MargrabeOptionArguments::new(),
      @options.MargrabeOptionResults::new(),
    )
    let events : Array[String] = []
    let hooks : @vanilla_mc.MCVanillaEngineHooks[
      Double,
      @options.MargrabeOptionArguments,
      @statistics.GeneralStatistics,
    ] = mc_test_hooks(
      get_exercise=_ => fail("unexpected default exercise lookup"),
      time_grid=_ => fail("unexpected time grid lookup for custom path source"),
      path_source=arguments => {
        events.push("source")
        let quantity = arguments.quantity1.unwrap().to_double()
        mc_test_paths(quantity, quantity * 2.0)
      },
      path_pricer=arguments => {
        events.push("pricer")
        let quantity = arguments.quantity2.unwrap().to_double()
        path => path * quantity
      },
      control_pricing_engine=_ => None,
      control_value=arguments => {
        events.push("control value")
        arguments.quantity2.unwrap().to_double()
      },
      control_path_pricer=_ => {
        events.push("control pricer")
        path => path
      },
      control_path_source=_ => {
        events.push("control source")
        mc_test_paths(1.0, 3.0)
      },
    )
    let engine = MargrabeMcTestEngine::{
      state: @vanilla_mc.MCVanillaEngineState::new(configuration, core, hooks),
    }
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let option = @options.MargrabeOption::new(2, 3, exercise)
    option.set_pricing_engine(engine)
    assert_eq(@valuation.Instrument::npv(option), 10.0)
    let results = @valuation.InstrumentEngineResults::instrument_results(
      core.get_results(),
    )
    assert_eq(results.error_estimate, None)
    let order = [
      "control value", "control pricer", "control source", "source", "pricer",
    ]
    assert_eq(events, order)
    let first_accumulator = engine.state.sample_accumulator()
    assert_eq(first_accumulator.samples(), 2)
    assert_eq(engine.state.value_with_samples(3), 32.0 / 3.0)
    assert_eq(first_accumulator.samples(), 3)
    assert_eq(events, order)
    events.clear()
    let next_option = @options.MargrabeOption::new(4, 2, exercise)
    next_option.set_pricing_engine(engine)
    assert_eq(@valuation.Instrument::npv(next_option), 12.0)
    assert_eq(engine.state.sample_accumulator().samples(), 2)
    assert_eq(first_accumulator.samples(), 3)
    assert_eq(events, order)
  })
}

///|
test "Monte Carlo sampling continues from the priced model" {
  let today = @time.Date::new(2026, 1, 1)
  let process_1d : &@processes.StochasticProcess1D = mc_test_process(today)
  let process = process_1d.stochastic_process_1d_as_process()
  let exercise = @valuation.EuropeanExercise::new(today.add_days(180))
  let hooks : @vanilla_mc.MCVanillaEngineHooks[
    Double,
    @valuation.OptionArguments,
    @statistics.GeneralStatistics,
  ] = {
    get_exercise: arguments => arguments.exercise.unwrap(),
    time_grid: None,
    make_path_source: (_, seed, _, _, _) => {
      let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed~)
      @montecarlo.McPathSource::new(
        next=() => @randomnumbers.Sample::new(rng.nextReal(), 1.0),
        antithetic=() => fail("unexpected antithetic path"),
      )
    },
    path_source: None,
    path_pricer: _ => path => path,
    new_statistics: @statistics.GeneralStatistics::new,
    samples: @statistics.GeneralStatistics::samples,
    mean: @statistics.GeneralStatistics::mean,
    error_estimate: stats => stats.error_estimate(),
    accumulate: (stats, value, weight) => stats.add(value, weight~),
    allows_error_estimate: true,
    control_pricing_engine: None,
    control_value: None,
    control_path_pricer: None,
    control_path_source: None,
  }
  let make_engine = samples => {
    let configuration = mc_test_configuration(
      process,
      control_variate=false,
      samples~,
    )
    let core = @valuation.GenericEngine::new(
      @valuation.OptionArguments::new(exercise~),
      @instruments.OneAssetOptionResults::new(),
    )
    @vanilla_mc.MCVanillaEngineState::for_vanilla_option(
      configuration, core, hooks,
    )
  }
  let engine = make_engine(1024)
  @valuation.AbstractPricingEngine::calculate(engine)
  let accumulator = engine.sample_accumulator()
  assert_eq(accumulator.samples(), 1024)
  let results = engine.core.get_results().instrument_results
  let initial_error = engine.error_estimate()
  assert_eq(results.error_estimate, Some(initial_error))

  let direct = make_engine(4096)
  @valuation.AbstractPricingEngine::calculate(direct)
  let direct_price = direct.core.get_results().instrument_results.value.unwrap()
  let direct_error = direct.error_estimate()
  assert_true(initial_error > direct_error)
  assert_eq(engine.value_with_samples(4096), direct_price)
  assert_eq(accumulator.samples(), 4096)
  assert_eq(engine.sample_accumulator().samples(), 4096)
  assert_eq(engine.error_estimate(), direct_error)
  assert_eq(results.error_estimate, Some(initial_error))
  @valuation.AbstractPricingEngine::reset(engine)
  assert_eq(results.value, None)
  assert_eq(results.error_estimate, None)
  assert_eq(engine.sample_accumulator().samples(), 4096)
  assert_eq(engine.error_estimate(), direct_error)
  try {
    ignore(engine.value_with_samples(1024))
    fail("expected a requirement error")
  } catch {
    @base.QlError::Requirement(message) =>
      assert_eq(
        message, "number of already simulated samples (4096) greater than requested samples (1024)",
      )
    error => raise error
  }

  engine.calculate(@base.null(), 1024, @base.null())
  let restarted = engine.sample_accumulator()
  assert_eq(restarted.samples(), 1024)
  assert_eq(accumulator.samples(), 4096)
  assert_eq(engine.error_estimate(), initial_error)
  let value = engine.value(direct_error, max_samples=4096)
  assert_true(restarted.samples() > 1024 && restarted.samples() <= 4096)
  assert_true(engine.error_estimate() <= direct_error)
  assert_eq(value, restarted.mean())
}
