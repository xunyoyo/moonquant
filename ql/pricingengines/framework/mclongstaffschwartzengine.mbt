// Ported from QuantLib v1.44 ql/pricingengines/mclongstaffschwartzengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Klaus Spanderen
// Copyright (C) 2007 StatPro Italia srl
// Copyright (C) 2015, 2016 Peter Caspers
// Copyright (C) 2015 Thema Consulting SA

///|
/// State for derived Longstaff-Schwartz Monte Carlo engines. The typed
/// `lsm_path_pricer` callback implements the C++ pure virtual hook (K0058).
/// The core and simulation provide the two inherited C++ interfaces.
#alias(MCLongstaffSchwartzEngine)
pub struct MCLongstaffSchwartzEngineBase[PathType, StateType, Arguments, Results, Statistics] {
  core : @valuation.GenericEngine[Arguments, Results]
  // Configuration corresponding to the C++ protected members.
  process : &@processes.StochasticProcess
  time_steps : Int32?
  time_steps_per_year : Int32?
  brownian_bridge : Bool
  required_samples : Int32
  required_tolerance : Double
  max_samples : Int32
  seed : UInt64
  required_calibration_samples : Int32
  brownian_bridge_calibration : Bool
  antithetic_variate_calibration : Bool
  seed_calibration : UInt64
  priv antithetic_variate : Bool
  priv control_variate : Bool
  priv get_exercise : (Arguments) -> &@valuation.Exercise raise
  priv lsm_path_pricer : (@lattice.TimeGrid) -> @montecarlo.LongstaffSchwartzPathPricer[
    PathType,
    StateType,
  ] raise
  priv make_calibration_source : (
    &@processes.StochasticProcess,
    @lattice.TimeGrid,
    Int32,
    UInt64,
    Bool,
  ) -> @montecarlo.McPathSource[PathType] raise
  priv make_pricing_source : (
    &@processes.StochasticProcess,
    @lattice.TimeGrid,
    Int32,
    UInt64,
    Bool,
  ) -> @montecarlo.McPathSource[PathType] raise
  priv new_statistics : () -> Statistics
  priv samples : (Statistics) -> Int32
  priv mean : (Statistics) -> Double raise
  priv error_estimate : (Statistics) -> Double raise
  priv accumulate : (Statistics, Double, Double) -> Unit raise
  priv allows_error_estimate : Bool
  priv control_path_pricer : (() -> (PathType) -> Double raise)?
  priv control_path_source : (() -> @montecarlo.McPathSource[PathType] raise)?
  priv control_pricing_engine : &@valuation.AbstractPricingEngine?
  priv control_value : (() -> Double raise)?
  mut calibration_model : @montecarlo.MonteCarloModel[
    PathType,
    Double,
    Statistics,
  ]?
  priv mut current_path_pricer : @montecarlo.LongstaffSchwartzPathPricer[
    PathType,
    StateType,
  ]?
  mut simulation : McSimulationBase[PathType, Double, Statistics]?
}

///|
/// Creates shared engine state and observes the stochastic process.
/// The `lsm_path_pricer` hook constructs a fresh pricer for the supplied grid
/// on each calculation. The two source factories select the respective RNG
/// policies and receive the sequence dimension, seed and Brownian bridge flag.
pub fn[PathType, StateType, Arguments, Results, Statistics] MCLongstaffSchwartzEngineBase::new(
  core : @valuation.GenericEngine[Arguments, Results],
  process : &@processes.StochasticProcess,
  time_steps : Int32?,
  time_steps_per_year : Int32?,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  control_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  required_calibration_samples~ : Int32 = @base.QL_MAX_INTEGER,
  brownian_bridge_calibration? : Bool,
  antithetic_variate_calibration? : Bool,
  seed_calibration? : UInt64,
  get_exercise~ : (Arguments) -> &@valuation.Exercise raise,
  lsm_path_pricer~ : (@lattice.TimeGrid) -> @montecarlo.LongstaffSchwartzPathPricer[
    PathType,
    StateType,
  ] raise,
  make_calibration_source~ : (
    &@processes.StochasticProcess,
    @lattice.TimeGrid,
    Int32,
    UInt64,
    Bool,
  ) -> @montecarlo.McPathSource[PathType] raise,
  make_pricing_source~ : (
    &@processes.StochasticProcess,
    @lattice.TimeGrid,
    Int32,
    UInt64,
    Bool,
  ) -> @montecarlo.McPathSource[PathType] raise,
  new_statistics~ : () -> Statistics,
  samples~ : (Statistics) -> Int32,
  mean~ : (Statistics) -> Double raise,
  error_estimate~ : (Statistics) -> Double raise,
  accumulate~ : (Statistics, Double, Double) -> Unit raise,
  allows_error_estimate~ : Bool,
  control_path_pricer? : () -> (PathType) -> Double raise,
  control_path_source? : () -> @montecarlo.McPathSource[PathType] raise,
  control_pricing_engine? : &@valuation.AbstractPricingEngine,
  control_value? : () -> Double raise,
) -> MCLongstaffSchwartzEngineBase[
  PathType,
  StateType,
  Arguments,
  Results,
  Statistics,
] raise @base.QlError {
  // Size is signed in the port (K0006) and Null<Size> maps to absence.
  let time_steps = time_steps.filter(steps => !@base.is_null(steps))
  let time_steps_per_year = time_steps_per_year.filter(steps => {
    !@base.is_null(steps)
  })
  match (time_steps, time_steps_per_year) {
    (None, None) => @base.ql_require(false, "no time steps provided")
    (Some(_), Some(_)) =>
      @base.ql_require(
        false, "both time steps and time steps per year were provided",
      )
    (Some(steps), None) =>
      @base.ql_require(
        steps > 0,
        "timeSteps must be positive, \{steps} not allowed",
      )
    (None, Some(steps)) =>
      @base.ql_require(
        steps > 0,
        "timeStepsPerYear must be positive, \{steps} not allowed",
      )
  }
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(process),
  )
  {
    core,
    process,
    time_steps,
    time_steps_per_year,
    brownian_bridge,
    antithetic_variate,
    control_variate,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    required_calibration_samples: if @base.is_null(required_calibration_samples) {
      2048
    } else {
      required_calibration_samples
    },
    brownian_bridge_calibration: brownian_bridge_calibration.unwrap_or(
      brownian_bridge,
    ),
    antithetic_variate_calibration: antithetic_variate_calibration.unwrap_or(
      antithetic_variate,
    ),
    // v1.44 compares the integer default Null<Size> to Null<Real>.
    // The different sentinels (K0011) leave the integer default effective.
    seed_calibration: seed_calibration.unwrap_or(
      @base.QL_MAX_INTEGER.to_uint64(),
    ),
    get_exercise,
    lsm_path_pricer,
    make_calibration_source,
    make_pricing_source,
    new_statistics,
    samples,
    mean,
    error_estimate,
    accumulate,
    allows_error_estimate,
    control_path_pricer,
    control_path_source,
    control_pricing_engine,
    control_value,
    calibration_model: None,
    current_path_pricer: None,
    simulation: None,
  }
}

///|
/// Protected C++ time-grid hook. Uses the current argument and process dates.
pub fn[PathType, StateType, Arguments, Results, Statistics] MCLongstaffSchwartzEngineBase::time_grid(
  self : MCLongstaffSchwartzEngineBase[
    PathType,
    StateType,
    Arguments,
    Results,
    Statistics,
  ],
) -> @lattice.TimeGrid raise {
  let exercise = (self.get_exercise)(self.core.get_arguments())
  let required_times : Array[Double] = []
  if exercise.type_() == @valuation.ExerciseType::American {
    required_times.push(
      @processes.StochasticProcess::time(self.process, exercise.last_date()),
    )
  } else {
    for date in exercise.dates() {
      let time = @processes.StochasticProcess::time(self.process, date)
      if time > 0.0 {
        required_times.push(time)
      }
    }
  }
  let steps = match (self.time_steps, self.time_steps_per_year) {
    (Some(steps), _) => steps
    (None, Some(steps_per_year)) => {
      @base.ql_require(!required_times.is_empty(), "no positive exercise times")
      let end = required_times[required_times.length() - 1]
      @cmp.maximum((steps_per_year.to_double() * end).to_int(), 1)
    }
    (None, None) => @base.ql_fail("time steps not specified")
  }
  @lattice.TimeGrid::from_iter_with_steps(required_times.iter(), steps)
}

///|
/// Protected C++ path-pricer hook. The calculation sets the active pricer.
pub fn[PathType, StateType, Arguments, Results, Statistics] MCLongstaffSchwartzEngineBase::path_pricer(
  self : MCLongstaffSchwartzEngineBase[
    PathType,
    StateType,
    Arguments,
    Results,
    Statistics,
  ],
) -> @montecarlo.LongstaffSchwartzPathPricer[PathType, StateType] raise @base.QlError {
  @base.ql_require(self.current_path_pricer is Some(_), "path pricer unknown")
  self.current_path_pricer.unwrap()
}

///|
/// Protected C++ pricing path-generator hook.
pub fn[PathType, StateType, Arguments, Results, Statistics] MCLongstaffSchwartzEngineBase::path_generator(
  self : MCLongstaffSchwartzEngineBase[
    PathType,
    StateType,
    Arguments,
    Results,
    Statistics,
  ],
) -> @montecarlo.McPathSource[PathType] raise {
  let factors = @processes.StochasticProcess::factors(self.process)
  let grid = self.time_grid()
  (self.make_pricing_source)(
    self.process,
    grid,
    factors * (grid.size() - 1),
    self.seed,
    self.brownian_bridge,
  )
}

///|
/// Collects calibration paths, fits the exercise policy and prices with it.
pub fn[
  PathType : @montecarlo.LongstaffSchwartzPathType,
  StateType : @montecarlo.EarlyExerciseState,
  Arguments,
  Results : @valuation.InstrumentEngineResults,
  Statistics,
] MCLongstaffSchwartzEngineBase::calculate(
  self : MCLongstaffSchwartzEngineBase[
    PathType,
    StateType,
    Arguments,
    Results,
    Statistics,
  ],
) -> Unit raise {
  let pricer = (self.lsm_path_pricer)(self.time_grid())
  self.current_path_pricer = Some(pricer)
  let factors = @processes.StochasticProcess::factors(self.process)
  let grid = self.time_grid()
  let calibration_source = (self.make_calibration_source)(
    self.process,
    grid,
    factors * (grid.size() - 1),
    self.seed_calibration,
    self.brownian_bridge_calibration,
  )
  let calibration_model = @montecarlo.MonteCarloModel::new(
    calibration_source,
    path => pricer.call(path),
    (self.new_statistics)(),
    self.accumulate,
    self.antithetic_variate_calibration,
  )
  self.calibration_model = Some(calibration_model)
  calibration_model.addSamples(self.required_calibration_samples)
  pricer.calibrate()
  // McSimulation's time-grid accessor is infallible. Its pricing source uses
  // the protected hook above, which computes its grid from the current inputs.
  let simulation = McSimulationBase::new(
    self.antithetic_variate,
    self.control_variate,
    path_source=() => self.path_generator(),
    path_pricer=fn() { path => pricer.call(path) },
    time_grid=fn() { grid },
    new_statistics=self.new_statistics,
    samples=self.samples,
    mean=self.mean,
    error_estimate=self.error_estimate,
    max_error=fn(error) { error },
    accumulate=self.accumulate,
    control_path_pricer?=self.control_path_pricer,
    control_path_source?=self.control_path_source,
    control_pricing_engine?=self.control_pricing_engine,
    control_value_provider?=self.control_value,
  )
  self.simulation = Some(simulation)
  simulation.calculate(
    self.required_tolerance,
    self.required_samples,
    self.max_samples,
  )
  let results = @valuation.InstrumentEngineResults::instrument_results(
    self.core.get_results(),
  )
  let value = (self.mean)(simulation.sampleAccumulator())
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
  results.additional_results["exerciseProbability"] = @valuation.AdditionalResult::Real(
    pricer.exercise_probability(),
  )
  if self.allows_error_estimate {
    results.set_values(
      value~,
      error_estimate=simulation.errorEstimate(),
      valuation_date?=results.valuation_date,
    )
  }
}

///|
pub impl[PathType, StateType, Arguments, Results, Statistics] @observe.Observable for MCLongstaffSchwartzEngineBase[
  PathType,
  StateType,
  Arguments,
  Results,
  Statistics,
] with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl[
  PathType : @montecarlo.LongstaffSchwartzPathType,
  StateType : @montecarlo.EarlyExerciseState,
  Arguments,
  Results : @valuation.PricingEngineResults + @valuation.InstrumentEngineResults,
  Statistics,
] @valuation.AbstractPricingEngine for MCLongstaffSchwartzEngineBase[
  PathType,
  StateType,
  Arguments,
  Results,
  Statistics,
] with fn reset(self) {
  self.core.reset()
}

///|
pub impl[
  PathType : @montecarlo.LongstaffSchwartzPathType,
  StateType : @montecarlo.EarlyExerciseState,
  Arguments,
  Results : @valuation.PricingEngineResults + @valuation.InstrumentEngineResults,
  Statistics,
] @valuation.AbstractPricingEngine for MCLongstaffSchwartzEngineBase[
  PathType,
  StateType,
  Arguments,
  Results,
  Statistics,
] with fn calculate(self) raise {
  MCLongstaffSchwartzEngineBase::calculate(self)
}
