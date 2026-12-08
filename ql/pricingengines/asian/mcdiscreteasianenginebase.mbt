// Ported from QuantLib v1.44 ql/pricingengines/asian/mcdiscreteasianenginebase.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2007, 2008 StatPro Italia srl

///|
/// All fixings are in the past or the only remaining fixing is at time zero.
pub suberror PastFixingsOnly {
  PastFixingsOnly
}

///|
/// Public Monte Carlo interface for a discrete Asian engine. It retains a
/// stable handle to the engine so each calculate call rebuilds its model from
/// the current option arguments and the original random seed.
pub struct MCDiscreteAsianSimulation[PathType, Statistics] {
  priv engine : MCDiscreteAveragingAsianEngineBase[PathType, Statistics]
}

///|
pub fn[PathType, Statistics : @statistics.ConvergenceStatisticsBase] MCDiscreteAsianSimulation::calculate(
  self : MCDiscreteAsianSimulation[PathType, Statistics],
  tolerance : Double,
  samples : Int32,
  max_samples : Int32,
) -> Unit raise {
  self.engine.calculate(tolerance, samples, max_samples)
}

///|
pub fn[PathType, Statistics] MCDiscreteAsianSimulation::value(
  self : MCDiscreteAsianSimulation[PathType, Statistics],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
  min_samples~ : Int32 = 1023,
) -> Double raise {
  self.engine.simulation_model().value(tolerance, max_samples~, min_samples~)
}

///|
pub fn[PathType, Statistics] MCDiscreteAsianSimulation::valueWithSamples(
  self : MCDiscreteAsianSimulation[PathType, Statistics],
  samples : Int32,
) -> Double raise {
  self.engine.value_with_samples(samples)
}

///|
pub fn[PathType, Statistics] MCDiscreteAsianSimulation::errorEstimate(
  self : MCDiscreteAsianSimulation[PathType, Statistics],
) -> Double raise {
  self.engine.error_estimate()
}

///|
pub fn[PathType, Statistics] MCDiscreteAsianSimulation::sampleAccumulator(
  self : MCDiscreteAsianSimulation[PathType, Statistics],
) -> Statistics raise {
  self.engine.sample_accumulator()
}

///|
/// Monte Carlo state shared by discrete Asian engines. Typed callbacks carry
/// the path, RNG and statistics policies of the C++ templates (K0058).
/// The process and simulation settings correspond to C++ protected members.
pub struct MCDiscreteAveragingAsianEngineBase[PathType, Statistics] {
  priv engine : @valuation.GenericEngine[
    @options.DiscreteAveragingAsianOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv mut simulation_ : @framework.McSimulationBase[
    PathType,
    Double,
    Statistics,
  ]?
  process : &@processes.StochasticProcess
  brownian_bridge : Bool
  antithetic_variate : Bool
  control_variate : Bool
  required_samples : Int32
  required_tolerance : Double
  max_samples : Int32
  seed : UInt64
  time_steps : Int32
  time_steps_per_year : Int32
  include_exercise_date : Bool
  priv allows_error_estimate : Bool
  priv generate_path_source : (@lattice.TimeGrid, Int32) -> @montecarlo.McPathSource[
    PathType,
  ] raise
  priv path_pricer : (
    @options.DiscreteAveragingAsianOptionArguments,
    @lattice.TimeGrid,
  ) -> ((PathType) -> Double raise) raise
  priv new_statistics : () -> Statistics
  priv control_pricing_engine : () -> &@options.DiscreteAveragingAsianOptionEngine? raise
  priv control_path_pricer : ((
    @options.DiscreteAveragingAsianOptionArguments,
    () -> @lattice.TimeGrid raise,
  ) -> ((PathType) -> Double raise) raise)?
  priv control_path_source : (() -> @montecarlo.McPathSource[PathType] raise)?
  priv time_grid_override : ((@options.DiscreteAveragingAsianOptionArguments) -> @lattice.TimeGrid raise)?
}

///|
/// Supplies the derived engine's path pricer and the template policy factories.
pub fn[PathType, Generator, Statistics] MCDiscreteAveragingAsianEngineBase::new(
  process : &@processes.StochasticProcess,
  brownian_bridge~ : Bool,
  antithetic_variate~ : Bool,
  control_variate~ : Bool,
  required_samples~ : Int32,
  required_tolerance~ : Double,
  max_samples~ : Int32,
  seed~ : UInt64,
  time_steps~ : Int32 = @base.null(),
  time_steps_per_year~ : Int32 = @base.null(),
  include_exercise_date~ : Bool = false,
  allows_error_estimate~ : Bool,
  make_sequence_generator~ : (Int32, UInt64) -> Generator raise,
  make_path_source~ : (
    &@processes.StochasticProcess,
    @lattice.TimeGrid,
    Generator,
    Bool,
  ) -> @montecarlo.McPathSource[PathType] raise,
  path_pricer~ : (
    @options.DiscreteAveragingAsianOptionArguments,
    @lattice.TimeGrid,
  ) -> ((PathType) -> Double raise) raise,
  new_statistics~ : () -> Statistics,
  control_pricing_engine~ : () -> &@options.DiscreteAveragingAsianOptionEngine? raise = fn() {
    None
  },
  control_path_pricer? : (
    @options.DiscreteAveragingAsianOptionArguments,
    () -> @lattice.TimeGrid raise,
  ) -> ((PathType) -> Double raise) raise,
  control_path_source? : () -> @montecarlo.McPathSource[PathType] raise,
  time_grid_override? : (@options.DiscreteAveragingAsianOptionArguments) -> @lattice.TimeGrid raise,
) -> MCDiscreteAveragingAsianEngineBase[PathType, Statistics] raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.DiscreteAveragingAsianOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  let generate_path_source = fn(grid, dimension) raise {
    let generator = make_sequence_generator(dimension, seed)
    make_path_source(process, grid, generator, brownian_bridge)
  }
  {
    engine,
    simulation_: None,
    process,
    brownian_bridge,
    antithetic_variate,
    control_variate,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    time_steps,
    time_steps_per_year,
    include_exercise_date,
    allows_error_estimate,
    generate_path_source,
    path_pricer,
    new_statistics,
    control_pricing_engine,
    control_path_pricer,
    control_path_source,
    time_grid_override,
  }
}

///|
/// Protected C++ time-grid hook. Fixings before the reference date are excluded.
pub fn[PathType, Statistics] MCDiscreteAveragingAsianEngineBase::time_grid(
  self : MCDiscreteAveragingAsianEngineBase[PathType, Statistics],
) -> @lattice.TimeGrid raise {
  let arguments = self.engine.get_arguments()
  match self.time_grid_override {
    Some(make_time_grid) => make_time_grid(arguments)
    None => self.default_time_grid(arguments)
  }
}

///|
/// Default protected C++ time-grid implementation.
fn[PathType, Statistics] MCDiscreteAveragingAsianEngineBase::default_time_grid(
  self : MCDiscreteAveragingAsianEngineBase[PathType, Statistics],
  arguments : @options.DiscreteAveragingAsianOptionArguments,
) -> @lattice.TimeGrid raise {
  let times : Array[Double] = []
  for date in arguments.fixing_dates {
    let time = @processes.StochasticProcess::time(self.process, date)
    if time >= 0.0 {
      times.push(time)
    }
  }
  if times.is_empty() || (times.length() == 1 && times[0] == 0.0) {
    raise PastFixingsOnly
  }
  let expiry = asian_exercise(arguments.exercise).last_date()
  let exercise_time = @processes.StochasticProcess::time(self.process, expiry)
  if self.include_exercise_date && exercise_time > times[times.length() - 1] {
    times.push(exercise_time)
  }
  if !@base.is_null(self.time_steps) {
    @lattice.TimeGrid::from_iter_with_steps(times.iter(), self.time_steps)
  } else if !@base.is_null(self.time_steps_per_year) {
    let steps = (self.time_steps_per_year.to_double() * exercise_time).to_int()
    @lattice.TimeGrid::from_iter_with_steps(times.iter(), steps)
  } else {
    @lattice.TimeGrid::from_iter(times.iter())
  }
}

///|
/// Protected C++ path-generator hook.
pub fn[PathType, Statistics] MCDiscreteAveragingAsianEngineBase::path_generator(
  self : MCDiscreteAveragingAsianEngineBase[PathType, Statistics],
) -> @montecarlo.McPathSource[PathType] raise {
  let factors = @processes.StochasticProcess::factors(self.process)
  let grid = self.time_grid()
  (self.generate_path_source)(grid, factors * (grid.size() - 1))
}

///|
/// Protected C++ control-variate pricing hook. The option-engine family
/// provides the typed arguments and results corresponding to the C++ casts.
pub fn[PathType, Statistics] MCDiscreteAveragingAsianEngineBase::control_variate_value(
  self : MCDiscreteAveragingAsianEngineBase[PathType, Statistics],
) -> Double raise {
  let control = (self.control_pricing_engine)()
  @base.ql_require(
    control is Some(_),
    "engine does not provide control variation pricing engine",
  )
  let control = control.unwrap()
  let core = control.core()
  core.get_arguments().assign_from(self.engine.get_arguments())
  @valuation.AbstractPricingEngine::calculate(control)
  let value = core.get_results().instrument_results.value.unwrap_or(
    @base.null(),
  )
  @base.ql_require(
    !@base.is_null(value),
    "engine does not provide control-variation price",
  )
  value
}

///|
/// Simulation state, including the sample accumulator, for derived engines.
pub fn[PathType, Statistics] MCDiscreteAveragingAsianEngineBase::simulation(
  self : MCDiscreteAveragingAsianEngineBase[PathType, Statistics],
) -> MCDiscreteAsianSimulation[PathType, Statistics] {
  { engine: self, }
}

///|
fn[PathType, Statistics] MCDiscreteAveragingAsianEngineBase::simulation_model(
  self : MCDiscreteAveragingAsianEngineBase[PathType, Statistics],
) -> @framework.McSimulationBase[PathType, Double, Statistics] raise @base.QlError {
  match self.simulation_ {
    Some(simulation) => simulation
    None => @base.ql_fail("Monte Carlo simulation has not been initialized")
  }
}

///|
fn[PathType, Statistics : @statistics.ConvergenceStatisticsBase] MCDiscreteAveragingAsianEngineBase::calculate_engine(
  self : MCDiscreteAveragingAsianEngineBase[PathType, Statistics],
) -> Unit raise {
  let grid = self.run_simulation(
    self.required_tolerance,
    self.required_samples,
    self.max_samples,
  )
  self.publish_results(grid)
}

///|
/// Rebuilds the simulation with the current arguments and samples using the
/// requested limits. The model is retained before sampling so its accumulator
/// remains inspectable when a sampling limit raises.
/// QuantLib's mcsimulation.hpp:174-193 rebuilds mcModel_ on each call (D0242, K0060).
fn[PathType, Statistics : @statistics.ConvergenceStatisticsBase] MCDiscreteAveragingAsianEngineBase::run_simulation(
  self : MCDiscreteAveragingAsianEngineBase[PathType, Statistics],
  tolerance : Double,
  samples : Int32,
  max_samples : Int32,
) -> @lattice.TimeGrid raise {
  @base.ql_require(
    !@base.is_null(tolerance) || !@base.is_null(samples),
    "neither tolerance nor number of samples set",
  )
  let arguments = self.engine.get_arguments()
  let (control_value, control_pricer, control_source) = if self.control_variate {
    let value = self.control_variate_value()
    @base.ql_require(
      self.control_path_pricer is Some(_),
      "engine does not provide control-variation path pricer",
    )
    let make_pricer = self.control_path_pricer.unwrap()
    let pricer = make_pricer(arguments, () => self.time_grid())
    let source = self.control_path_source.map(make_source => {
      let source = make_source()
      let ready : () -> @montecarlo.McPathSource[PathType] raise = () => source
      ready
    })
    (Some(value), Some(fn() { pricer }), source)
  } else {
    (None, None, None)
  }

  let factors = @processes.StochasticProcess::factors(self.process)
  let grid = self.time_grid()
  let path_source = (self.generate_path_source)(
    grid,
    factors * (grid.size() - 1),
  )
  let path_pricer = (self.path_pricer)(arguments, grid)
  let simulation = @framework.McSimulationBase::new(
    self.antithetic_variate,
    self.control_variate,
    path_source=() => path_source,
    path_pricer=() => path_pricer,
    time_grid=fn() { grid },
    new_statistics=self.new_statistics,
    samples=stats => @statistics.ConvergenceStatisticsBase::samples(stats),
    mean=stats => @statistics.ConvergenceStatisticsBase::mean(stats),
    error_estimate=stats => {
      @statistics.ConvergenceStatisticsBase::error_estimate(stats)
    },
    max_error=value => value,
    accumulate=(stats, value, weight) => {
      @statistics.ConvergenceStatisticsBase::add_sample(stats, value, weight)
    },
    control_value?,
    control_path_pricer?=control_pricer,
    control_path_source?=control_source,
  )
  self.simulation_ = Some(simulation)
  simulation.calculate(tolerance, samples, max_samples)
  grid
}

///|
fn[PathType, Statistics : @statistics.ConvergenceStatisticsBase] MCDiscreteAveragingAsianEngineBase::publish_results(
  self : MCDiscreteAveragingAsianEngineBase[PathType, Statistics],
  grid : @lattice.TimeGrid,
) -> Unit raise {
  let simulation = self.simulation_model()
  let results = self.engine.get_results().instrument_results
  let mean = @statistics.ConvergenceStatisticsBase::mean(
    simulation.sampleAccumulator(),
  )
  let value = if self.control_variate { @cmp.maximum(0.0, mean) } else { mean }
  results.set_values(value~)
  if self.allows_error_estimate {
    results.set_values(value~, error_estimate=simulation.errorEstimate())
  }

  // D0229 maps the TimeGrid at mcdiscreteasianenginebase.hpp:104 to two vectors.
  results.additional_results["TimeGrid"] = @valuation.Vector(
    grid.iter().collect(),
  )
  results.additional_results["TimeGridMandatoryTimes"] = @valuation.Vector(
    grid.mandatory_times(),
  )
}

///|
/// Initializes and samples a new model with the caller's limits, as in
/// McSimulation::calculate. Use value or value_with_samples to extend it.
pub fn[PathType, Statistics : @statistics.ConvergenceStatisticsBase] MCDiscreteAveragingAsianEngineBase::calculate(
  self : MCDiscreteAveragingAsianEngineBase[PathType, Statistics],
  tolerance : Double,
  samples : Int32,
  max_samples : Int32,
) -> Unit raise {
  ignore(self.run_simulation(tolerance, samples, max_samples))
}

///|
/// Extends the retained simulation to the requested total sample count.
pub fn[PathType, Statistics] MCDiscreteAveragingAsianEngineBase::value_with_samples(
  self : MCDiscreteAveragingAsianEngineBase[PathType, Statistics],
  samples : Int32,
) -> Double raise {
  self.simulation_model().valueWithSamples(samples)
}

///|
/// Extends the retained simulation until its error estimate meets tolerance.
pub fn[PathType, Statistics] MCDiscreteAveragingAsianEngineBase::value(
  self : MCDiscreteAveragingAsianEngineBase[PathType, Statistics],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
) -> Double raise {
  self.simulation_model().value(tolerance, max_samples~)
}

///|
/// Returns the retained simulation's error estimate.
pub fn[PathType, Statistics] MCDiscreteAveragingAsianEngineBase::error_estimate(
  self : MCDiscreteAveragingAsianEngineBase[PathType, Statistics],
) -> Double raise {
  self.simulation_model().errorEstimate()
}

///|
/// Returns the retained simulation's accumulated statistics.
pub fn[PathType, Statistics] MCDiscreteAveragingAsianEngineBase::sample_accumulator(
  self : MCDiscreteAveragingAsianEngineBase[PathType, Statistics],
) -> Statistics raise {
  self.simulation_model().sampleAccumulator()
}

///|
pub impl[PathType, Statistics] @observe.Observable for MCDiscreteAveragingAsianEngineBase[
  PathType,
  Statistics,
] with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl[PathType, Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCDiscreteAveragingAsianEngineBase[
  PathType,
  Statistics,
] with fn reset(self) {
  self.engine.reset()
}

///|
pub impl[PathType, Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCDiscreteAveragingAsianEngineBase[
  PathType,
  Statistics,
] with fn calculate(self) raise {
  MCDiscreteAveragingAsianEngineBase::calculate_engine(self)
}

///|
pub impl[PathType, Statistics : @statistics.ConvergenceStatisticsBase] @options.DiscreteAveragingAsianOptionEngine for MCDiscreteAveragingAsianEngineBase[
  PathType,
  Statistics,
] with fn core(self) {
  self.engine
}
