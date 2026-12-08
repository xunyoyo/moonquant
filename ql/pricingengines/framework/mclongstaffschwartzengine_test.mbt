///|
priv struct LongstaffSchwartzTestProcess {
  state : @processes.StochasticProcess1DBase
  node_ : @observe.Node
  reference_date : @ref.Ref[@time.Date]
}

///|
impl @observe.Observable for LongstaffSchwartzTestProcess with fn node(self) {
  self.node_
}

///|
impl @processes.StochasticProcess1D for LongstaffSchwartzTestProcess with fn base_1d(
  self,
) {
  self.state
}

///|
impl @processes.StochasticProcess1D for LongstaffSchwartzTestProcess with fn x0(
  _self,
) raise {
  100.0
}

///|
impl @processes.StochasticProcess1D for LongstaffSchwartzTestProcess with fn drift(
  _self,
  _time,
  _value,
) raise {
  0.0
}

///|
impl @processes.StochasticProcess1D for LongstaffSchwartzTestProcess with fn diffusion(
  _self,
  _time,
  _value,
) raise {
  1.0
}

///|
impl @processes.StochasticProcess1D for LongstaffSchwartzTestProcess with fn time(
  self,
  date,
) raise {
  date.days_since(self.reference_date.val).to_double() / 365.0
}

///|
test "Longstaff-Schwartz grid converts Bermudan exercise dates and skips past times" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let process_1d : &@processes.StochasticProcess1D = LongstaffSchwartzTestProcess::{
    state: @processes.StochasticProcess1DBase::new(),
    node_: @observe.Node::new(),
    reference_date: Ref(reference_date),
  }
  let process : &@processes.StochasticProcess = process_1d.stochastic_process_1d_as_process()
  let exercise : &@valuation.Exercise = @valuation.BermudanExercise::new([
    @time.Date::new(2024, 12, 31),
    @time.Date::new(2025, 1, 11),
    @time.Date::new(2025, 1, 31),
  ])
  let engine = longstaff_schwartz_test_engine(
    process,
    fn() { exercise },
    Some(4),
    None,
  )
  let grid = engine.time_grid()
  assert_eq(grid.size(), 5)
  assert_eq(grid.mandatory_times().length(), 2)
  assert_eq(grid.mandatory_times()[0], 10.0 / 365.0)
  assert_eq(grid.mandatory_times()[1], 30.0 / 365.0)
}

///|
test "Longstaff-Schwartz American grid uses the last exercise date" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let process_1d : &@processes.StochasticProcess1D = LongstaffSchwartzTestProcess::{
    state: @processes.StochasticProcess1DBase::new(),
    node_: @observe.Node::new(),
    reference_date: Ref(reference_date),
  }
  let process : &@processes.StochasticProcess = process_1d.stochastic_process_1d_as_process()
  let exercise : &@valuation.Exercise = @valuation.AmericanExercise::new(
    @time.Date::new(2025, 1, 10),
    @time.Date::new(2025, 1, 31),
  )
  let engine = longstaff_schwartz_test_engine(
    process,
    fn() { exercise },
    Some(3),
    None,
  )
  let grid = engine.time_grid()
  assert_eq(grid.size(), 4)
  assert_eq(grid.mandatory_times(), [30.0 / 365.0])
}

///|
test "Longstaff-Schwartz recalculates the grid after exercise and reference-date changes" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let process_value = LongstaffSchwartzTestProcess::{
    state: @processes.StochasticProcess1DBase::new(),
    node_: @observe.Node::new(),
    reference_date: Ref(reference_date),
  }
  let process_1d : &@processes.StochasticProcess1D = process_value
  let process : &@processes.StochasticProcess = process_1d.stochastic_process_1d_as_process()
  let first_exercise : &@valuation.Exercise = @valuation.BermudanExercise::new([
    @time.Date::new(2025, 1, 11),
    @time.Date::new(2025, 1, 31),
  ])
  let current_exercise = Ref(first_exercise)
  let engine = longstaff_schwartz_test_engine(
    process,
    fn() { current_exercise.val },
    Some(4),
    None,
  )
  assert_eq(engine.time_grid().mandatory_times(), [10.0 / 365.0, 30.0 / 365.0])
  process_value.reference_date.val = @time.Date::new(2025, 1, 16)
  let rolled_grid = engine.time_grid()
  assert_eq(rolled_grid.mandatory_times(), [15.0 / 365.0])
  let second_exercise : &@valuation.Exercise = @valuation.AmericanExercise::new(
    @time.Date::new(2025, 1, 16),
    @time.Date::new(2025, 2, 15),
  )
  current_exercise.val = second_exercise
  assert_eq(engine.time_grid().mandatory_times(), [30.0 / 365.0])
}

///|
fn longstaff_schwartz_test_engine(
  process : &@processes.StochasticProcess,
  get_exercise : () -> &@valuation.Exercise,
  time_steps : Int32?,
  time_steps_per_year : Int32?,
) -> MCLongstaffSchwartzEngine[
  @montecarlo.Path,
  Double,
  Unit,
  @valuation.InstrumentResults,
  Unit,
] raise {
  let unused_source = fn(_process, _grid, _dimension, _seed, _bridge) raise {
    @base.ql_fail("unused path source")
  }
  MCLongstaffSchwartzEngine::new(
    @valuation.GenericEngine::new((), @valuation.InstrumentResults::new()),
    process,
    time_steps,
    time_steps_per_year,
    false,
    false,
    false,
    32,
    @base.null(),
    @base.null(),
    0UL,
    get_exercise=fn(_) { get_exercise() },
    lsm_path_pricer=_ => @base.ql_fail("unused path pricer"),
    make_calibration_source=unused_source,
    make_pricing_source=unused_source,
    new_statistics=fn() { () },
    samples=fn(_) { 0 },
    mean=fn(_) { 0.0 },
    error_estimate=fn(_) { 0.0 },
    accumulate=fn(_, _, _) { () },
    allows_error_estimate=false,
  )
}

///|
impl @processes.StochasticProcess1D for LongstaffSchwartzTestProcess with fn factors(
  _,
) {
  3
}

///|
fn longstaff_schwartz_test_sample(
  grid : @lattice.TimeGrid,
  terminal_value : Double,
) -> @randomnumbers.Sample[@montecarlo.Path] raise {
  let path = @montecarlo.Path::new(grid)
  path.set_back(terminal_value)
  @randomnumbers.Sample::new(path, 1.0)
}

///|
test "Longstaff-Schwartz collects calibration samples, fits continuation and reuses the fitted pricer" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let process_1d : &@processes.StochasticProcess1D = LongstaffSchwartzTestProcess::{
    state: @processes.StochasticProcess1DBase::new(),
    node_: @observe.Node::new(),
    reference_date: Ref(reference_date),
  }
  let process : &@processes.StochasticProcess = process_1d.stochastic_process_1d_as_process()
  let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
    reference_date.add_days(365),
  )
  let args = @valuation.OptionArguments::new(exercise~)
  let results = @valuation.InstrumentResults::new()
  let core = @valuation.GenericEngine::new(args, results)
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
    reference_date,
    @quotes.make_quote_handle(0.0),
  )
  let grids : Array[Array[Double]] = []
  let calibration_runs : Array[(Int32, UInt64, Bool)] = []
  let pricing_runs : Array[(Int32, UInt64, Bool)] = []
  let calibrated_paths : Array[Array[Double]] = []
  let antithetic_draws = Ref(0)
  let error_at_result : Array[(Double?, Double)] = []
  let engine = MCLongstaffSchwartzEngine::new(
    core,
    process,
    None,
    Some(2),
    true,
    false,
    false,
    2,
    @base.null(),
    @base.null(),
    37UL,
    required_calibration_samples=3,
    brownian_bridge_calibration=false,
    antithetic_variate_calibration=true,
    seed_calibration=73UL,
    get_exercise=fn(args) {
      guard args.exercise is Some(exercise) else {
        return @base.ql_fail("no exercise given")
      }
      exercise
    },
    lsm_path_pricer=fn(grid) {
      grids.push(grid.mandatory_times())
      let exercise_pricer = @montecarlo.EarlyExercisePathPricer::new(
        call=fn(path : @montecarlo.Path, i) {
          if i == path.length() - 1 {
            path.back()
          } else {
            1.0
          }
        },
        state=fn(path : @montecarlo.Path, i) { path[i] },
        basis_system=fn() { [fn(_ : Double) { 1.0 }] },
      )
      @montecarlo.LongstaffSchwartzPathPricer::new(
        grid,
        exercise_pricer,
        curve,
        post_processing=fn(i, _, prices, _) {
          if i == grid.size() - 1 {
            calibrated_paths.push(prices)
          }
        },
      )
    },
    make_calibration_source=fn(_, grid, dimension, seed, bridge) {
      calibration_runs.push((dimension, seed, bridge))
      @montecarlo.McPathSource::new(
        next=fn() { longstaff_schwartz_test_sample(grid, 10.0) },
        antithetic=fn() {
          antithetic_draws.val += 1
          longstaff_schwartz_test_sample(grid, 12.0)
        },
      )
    },
    make_pricing_source=fn(_, grid, dimension, seed, bridge) {
      pricing_runs.push((dimension, seed, bridge))
      let draws = Ref(0)
      @montecarlo.McPathSource::new(
        next=fn() {
          draws.val += 1
          let payoff = if draws.val == 1 && pricing_runs.length() == 1 {
            4.0
          } else {
            0.0
          }
          longstaff_schwartz_test_sample(grid, payoff)
        },
        antithetic=() => @base.ql_fail("unexpected pricing antithetic sample"),
      )
    },
    new_statistics=fn() { @statistics.GeneralStatistics::new() },
    samples=fn(statistics) { statistics.samples() },
    mean=fn(statistics) { statistics.mean() },
    error_estimate=fn(statistics) {
      guard results.additional_results.get("exerciseProbability")
        is Some(Real(probability)) else {
        return @base.ql_fail("exercise probability must precede error estimate")
      }
      error_at_result.push((results.value, probability))
      statistics.error_estimate()
    },
    accumulate=fn(statistics, value, weight) { statistics.add(value, weight~) },
    allows_error_estimate=true,
  )
  let no_pricer = Ok(engine.path_pricer()) catch { error => Err(error) }
  assert_true(
    no_pricer is Err(@base.QlError::Requirement("path pricer unknown")),
  )

  let abstract_engine : &@valuation.AbstractPricingEngine = engine
  abstract_engine.calculate()
  assert_eq(antithetic_draws.val, 3)
  assert_eq(calibrated_paths, [[10.0, 12.0, 10.0, 12.0, 10.0, 12.0]])
  assert_eq(calibration_runs, [(6, 73UL, false)])
  assert_eq(pricing_runs, [(6, 37UL, true)])
  assert_eq(results.value, Some(2.0))
  assert_eq(results.error_estimate, Some(2.0))
  assert_eq(engine.path_pricer().exercise_probability(), 0.5)
  assert_true(
    results.additional_results.get("exerciseProbability") is Some(Real(0.5)),
  )

  abstract_engine.reset()
  args.set_exercise(
    Some(@valuation.EuropeanExercise::new(reference_date.add_days(146))),
  )
  engine.calculate()
  assert_eq(grids, [[1.0], [0.4]])
  assert_eq(calibration_runs, [(6, 73UL, false), (3, 73UL, false)])
  assert_eq(pricing_runs, [(6, 37UL, true), (3, 37UL, true)])
  assert_eq(antithetic_draws.val, 6)
  assert_eq(calibrated_paths.length(), 2)
  assert_eq(results.value, Some(0.0))
  assert_eq(engine.path_pricer().exercise_probability(), 0.0)
  assert_eq(error_at_result, [(Some(2.0), 0.5), (Some(0.0), 0.0)])
}

///|
test "Longstaff-Schwartz default calibration configuration and pricing RNG without error estimates" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let process_1d : &@processes.StochasticProcess1D = LongstaffSchwartzTestProcess::{
    state: @processes.StochasticProcess1DBase::new(),
    node_: @observe.Node::new(),
    reference_date: Ref(reference_date),
  }
  let process : &@processes.StochasticProcess = process_1d.stochastic_process_1d_as_process()
  let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
    reference_date.add_days(365),
  )
  let results = @valuation.InstrumentResults::new(error_estimate=17.0)
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
    reference_date,
    @quotes.make_quote_handle(0.0),
  )
  let calibration_settings : Array[(UInt64, Bool)] = []
  let regular_draws = Ref(0)
  let antithetic_draws = Ref(0)
  let engine = MCLongstaffSchwartzEngine::new(
    @valuation.GenericEngine::new((), results),
    process,
    Some(1),
    None,
    true,
    true,
    false,
    1,
    @base.null(),
    @base.null(),
    0UL,
    get_exercise=fn(_) { exercise },
    lsm_path_pricer=fn(grid) {
      let exercise_pricer = @montecarlo.EarlyExercisePathPricer::new(
        call=fn(path : @montecarlo.Path, _) { path.back() },
        state=fn(path : @montecarlo.Path, _) { path.back() },
        basis_system=fn() { [fn(_ : Double) { 1.0 }] },
      )
      @montecarlo.LongstaffSchwartzPathPricer::new(grid, exercise_pricer, curve)
    },
    make_calibration_source=fn(_, grid, _, seed, bridge) {
      calibration_settings.push((seed, bridge))
      @montecarlo.McPathSource::new(
        next=fn() {
          regular_draws.val += 1
          longstaff_schwartz_test_sample(grid, 1.0)
        },
        antithetic=fn() {
          antithetic_draws.val += 1
          longstaff_schwartz_test_sample(grid, 1.0)
        },
      )
    },
    make_pricing_source=fn(_, grid, _, _, _) {
      @montecarlo.McPathSource::new(
        next=fn() { longstaff_schwartz_test_sample(grid, 3.0) },
        antithetic=fn() { longstaff_schwartz_test_sample(grid, 1.0) },
      )
    },
    new_statistics=fn() { @statistics.GeneralStatistics::new() },
    samples=fn(statistics) { statistics.samples() },
    mean=fn(statistics) { statistics.mean() },
    error_estimate=_ => @base.ql_fail("pricing RNG cannot estimate errors"),
    accumulate=fn(statistics, value, weight) { statistics.add(value, weight~) },
    allows_error_estimate=false,
  )
  engine.calculate()
  assert_eq(calibration_settings, [(2147483647UL, true)])
  assert_eq(regular_draws.val, 2048)
  assert_eq(antithetic_draws.val, 2048)
  assert_eq(results.value, Some(2.0))
  assert_eq(results.error_estimate, Some(17.0))
  assert_true(
    results.additional_results.get("exerciseProbability") is Some(Real(1.0)),
  )
}
