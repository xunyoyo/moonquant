// Ported from QuantLib v1.44 ql/experimental/mcbasket/mclongstaffschwartzpathengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Andrea Odetti

///|
/// D0336 fixes this base to its sole QuantLib v1.44 derived product,
/// MCAmericanPathEngine, whose engine uses PathMultiAssetOption arguments.
type PathEngineCore = @valuation.GenericEngine[
  PathMultiAssetOptionArguments,
  PathMultiAssetOptionResults,
]

///|
type MultiPathSource = @montecarlo.McPathSource[@montecarlo.MultiPath]

///|
type MultiPathPrice = (@montecarlo.MultiPath) -> Double raise

///|
pub type MCLongstaffSchwartzPathEnginePathType = @montecarlo.MultiPath

///|
pub type MCLongstaffSchwartzPathEnginePathGeneratorType = MultiPathSource

///|
pub type MCLongstaffSchwartzPathEnginePathPricerType = MultiPathPrice

///|
pub type MCLongstaffSchwartzPathEngineStatsType = @statistics.Statistics

///|
type PathBasketSourceFactory = (
  &@processes.StochasticProcess,
  @lattice.TimeGrid,
  Int32,
  UInt64,
  Bool,
) -> MultiPathSource raise

///|
type PathBasketSimulation[Stats] = @framework.McSimulationBase[
  @montecarlo.MultiPath,
  Double,
  Stats,
]

///|
type LongstaffSchwartzPathBasketSimulation = PathBasketSimulation[
  @statistics.Statistics,
]

///|
type LongstaffSchwartzPricerFactory = (
  PathEngineCore,
  &@processes.StochasticProcess,
  @lattice.TimeGrid,
) -> &LongstaffSchwartzMultiPathPricerBehavior raise

///|
type LongstaffSchwartzPricingPricer = (
  &LongstaffSchwartzMultiPathPricerBehavior?,
) -> MultiPathPrice raise

///|
fn validate_path_engine_steps(
  steps : Int32,
  steps_per_year : Int32,
) -> Unit raise @base.QlError {
  let fixed = !@base.is_null(steps)
  let yearly = !@base.is_null(steps_per_year)
  @base.ql_require(fixed || yearly, "no time steps provided")
  @base.ql_require(
    !(fixed && yearly),
    "both time steps and time steps per year were provided",
  )
  @base.ql_require(
    steps > 0,
    "timeSteps must be positive, \{steps} not allowed",
  )
  @base.ql_require(
    steps_per_year > 0,
    "timeStepsPerYear must be positive, \{steps_per_year} not allowed",
  )
}

///|
fn path_engine_grid(
  process : &@processes.StochasticProcess,
  dates : Array[@time.Date],
  steps : Int32,
  steps_per_year : Int32,
) -> @lattice.TimeGrid raise {
  let times : Array[Double] = []
  for date in dates {
    times.push(process.time(date))
  }
  @base.ql_require(!times.is_empty(), "empty time sequence")
  let count = if @base.is_null(steps) {
    (steps_per_year.to_double() * times[times.length() - 1]).to_int()
  } else {
    steps
  }
  @lattice.TimeGrid::from_iter_with_steps(times.iter(), count)
}

///|
fn[G : @montecarlo.MonteCarloSequenceGenerator, R] make_multi_path_source(
  rng : @montecarlo.MultiVariate[R, G],
  process : &@processes.StochasticProcess,
  grid : @lattice.TimeGrid,
  dimension : Int32,
  seed : UInt64,
  brownian_bridge : Bool,
) -> MultiPathSource raise {
  let sequence = rng.make_sequence_generator(dimension, seed)
  @montecarlo.McPathSource::from_multi_path_generator(
    @montecarlo.MultiPathGenerator::new(
      process,
      grid,
      sequence,
      brownian_bridge~,
    ),
  )
}

///|
fn default_path_statistics() -> @statistics.Statistics {
  @statistics.Statistics::new()
}

///|
/// K0033: return a value copy so callers cannot mutate the engine's accumulator.
/// D0336 and D0346 keep this engine on QuantLib's default Statistics type.
fn copy_path_statistics(
  statistics : @statistics.Statistics,
) -> @statistics.Statistics raise {
  let gaussian = @statistics.GenericRiskStatistics::base_statistics(statistics)
  let general = @statistics.GenericGaussianStatistics::base_statistics(gaussian)
  let samples = @statistics.GeneralStatistics::data(general)
  let values : Array[Double] = []
  let weights : Array[Double] = []
  for (value, weight) in samples {
    values.push(value)
    weights.push(weight)
  }
  let result = @statistics.Statistics::new()
  result.add_sequence(values, weights~)
  result
}

///|
fn require_path_simulation_target(
  tolerance : Double,
  samples : Int32,
) -> Unit raise @base.QlError {
  @base.ql_require(
    !@base.is_null(tolerance) || !@base.is_null(samples),
    "neither tolerance nor number of samples set",
  )
}

///|
fn[Stats : @statistics.ConvergenceStatisticsBase] new_path_engine_simulation(
  antithetic : Bool,
  control : Bool,
  path_source~ : MultiPathSource,
  path_pricer~ : MultiPathPrice,
  time_grid~ : @lattice.TimeGrid,
  statistics : Stats,
  control_path_pricer? : MultiPathPrice,
  control_path_source? : MultiPathSource,
  control_pricing_engine? : &@valuation.AbstractPricingEngine,
  control_value? : Double,
) -> PathBasketSimulation[Stats] {
  @framework.McSimulationBase::new(
    antithetic,
    control,
    path_source=() => path_source,
    path_pricer=() => path_pricer,
    time_grid=() => time_grid,
    new_statistics=() => statistics,
    samples=stat => @statistics.ConvergenceStatisticsBase::samples(stat),
    mean=stat => @statistics.ConvergenceStatisticsBase::mean(stat),
    error_estimate=stat => {
      @statistics.ConvergenceStatisticsBase::error_estimate(stat)
    },
    max_error=error => error,
    accumulate=(stat, value, weight) => {
      @statistics.ConvergenceStatisticsBase::add_sample(stat, value, weight)
    },
    control_path_pricer?=control_path_pricer.map(pricer => () => pricer),
    control_path_source?=control_path_source.map(source => () => source),
    control_pricing_engine?,
    control_value?,
  )
}

///|
fn[Stats : @statistics.ConvergenceStatisticsBase] store_path_engine_results(
  results : @valuation.InstrumentResults,
  simulation : PathBasketSimulation[Stats],
  allows_error_estimate : Bool,
) -> Unit raise {
  let value = @statistics.ConvergenceStatisticsBase::mean(
    simulation.sampleAccumulator(),
  )
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
  if allows_error_estimate {
    results.set_values(
      value~,
      error_estimate=simulation.errorEstimate(),
      valuation_date?=results.valuation_date,
    )
  }
}

///|
/// Shared state for the C++ abstract Longstaff-Schwartz path engine (K0016).
/// D0336 and D0346 bind the engine and its derived trait to default Statistics.
pub struct MCLongstaffSchwartzPathEngineBase {
  core : PathEngineCore
  process : &@processes.StochasticProcess
  time_steps : Int32
  time_steps_per_year : Int32
  brownian_bridge : Bool
  required_samples : Int32
  required_tolerance : Double
  max_samples : Int32
  seed : UInt64
  calibration_samples : Int32
  calibration_seed : UInt64
  calibration_brownian_bridge : Bool
  calibration_antithetic_variate : Bool
  antithetic_variate : Bool
  control_variate : Bool
  priv control_variate_enabled : () -> Bool
  priv make_source : PathBasketSourceFactory
  priv new_statistics : () -> @statistics.Statistics
  priv allows_error_estimate : Bool
  priv control_path_pricer : (() -> MultiPathPrice raise)?
  priv control_path_source : (() -> MultiPathSource raise)?
  priv control_pricing_engine : &@valuation.AbstractPricingEngine?
  priv control_value : (() -> Double raise)?
  priv make_time_grid : PathBasketTimeGridFactory
  priv make_lsm_path_pricer : LongstaffSchwartzPricerFactory
  priv make_path_pricer : LongstaffSchwartzPricingPricer
  priv mut lsm_path_pricer : &LongstaffSchwartzMultiPathPricerBehavior?
  priv mut current_statistics : @statistics.Statistics?
  priv mut simulation : LongstaffSchwartzPathBasketSimulation?
}

///|
/// D0336 and D0346 keep the derived engine on the default Statistics type.
pub(open) trait MCLongstaffSchwartzPathEngine: PathMultiAssetOptionEngine {
  fn base(Self) -> MCLongstaffSchwartzPathEngineBase
}

///|
pub fn MCLongstaffSchwartzPathEngineBase::new(
  process : &@processes.StochasticProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  control_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  calibration_samples~ : Int32 = @base.QL_MAX_INTEGER,
  calibration_seed~ : UInt64 = 0,
  calibration_brownian_bridge~ : Bool = brownian_bridge,
  calibration_antithetic_variate~ : Bool = antithetic_variate,
  lsm_path_pricer~ : LongstaffSchwartzPricerFactory,
  path_pricer~ : LongstaffSchwartzPricingPricer = pricer => {
    guard pricer is Some(path_pricer) else {
      @base.ql_fail("path pricer unknown")
    }
    path => path_pricer.call(path)
  },
  make_source~ : PathBasketSourceFactory = default_path_basket_source,
  make_time_grid~ : PathBasketTimeGridFactory = path_engine_grid,
  allows_error_estimate~ : Bool = true,
  control_path_pricer? : () -> MultiPathPrice raise,
  control_path_source? : () -> MultiPathSource raise,
  control_pricing_engine? : &@valuation.AbstractPricingEngine,
  control_value? : () -> Double raise,
  control_variate_enabled? : () -> Bool,
  new_statistics~ : () -> @statistics.Statistics = default_path_statistics,
) -> Self raise @base.QlError {
  validate_path_engine_steps(time_steps, time_steps_per_year)
  let core = @valuation.GenericEngine::new(
    PathMultiAssetOptionArguments::new(),
    PathMultiAssetOptionResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @processes.StochasticProcess::node(process),
  )
  {
    core,
    process,
    time_steps,
    time_steps_per_year,
    brownian_bridge,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    calibration_seed,
    calibration_brownian_bridge,
    calibration_antithetic_variate,
    calibration_samples: if @base.is_null(calibration_samples) {
      2048
    } else {
      calibration_samples
    },
    antithetic_variate,
    control_variate,
    control_variate_enabled: control_variate_enabled.unwrap_or(() =>
      control_variate),
    make_source,
    make_time_grid,
    new_statistics,
    allows_error_estimate,
    control_path_pricer,
    control_path_source,
    control_pricing_engine,
    control_value,
    make_lsm_path_pricer: lsm_path_pricer,
    make_path_pricer: path_pricer,
    lsm_path_pricer: None,
    current_statistics: None,
    simulation: None,
  }
}

///|
/// C++ protected time-grid hook.
pub fn MCLongstaffSchwartzPathEngineBase::time_grid(
  self : Self,
) -> @lattice.TimeGrid raise {
  (self.make_time_grid)(
    self.process,
    self.core.get_arguments().fixing_dates,
    self.time_steps,
    self.time_steps_per_year,
  )
}

///|
/// C++ protected path-generator hook.
pub fn MCLongstaffSchwartzPathEngineBase::path_generator(
  self : Self,
) -> MultiPathSource raise {
  let (source, _) = self.path_generator_with_grid()
  source
}

///|
fn MCLongstaffSchwartzPathEngineBase::path_generator_with_grid(
  self : Self,
) -> (MultiPathSource, @lattice.TimeGrid) raise {
  self.path_generator_with_configuration(self.seed, self.brownian_bridge)
}

///|
fn MCLongstaffSchwartzPathEngineBase::path_generator_with_configuration(
  self : Self,
  seed : UInt64,
  brownian_bridge : Bool,
) -> (MultiPathSource, @lattice.TimeGrid) raise {
  let factors = self.process.factors()
  let grid = self.time_grid()
  let source = (self.make_source)(
    self.process,
    grid,
    factors * (grid.size() - 1),
    seed,
    brownian_bridge,
  )
  (source, grid)
}

///|
/// C++ protected path-pricer hook.
pub fn MCLongstaffSchwartzPathEngineBase::path_pricer(
  self : Self,
) -> MultiPathPrice raise {
  (self.make_path_pricer)(self.lsm_path_pricer)
}

///|
/// Implements the C++ engine's calculate method. Concrete engines delegate
/// their AbstractPricingEngine::calculate implementation here.
pub fn &MCLongstaffSchwartzPathEngine::calculate_lsm(
  self : &MCLongstaffSchwartzPathEngine,
) -> Unit raise {
  let base = self.base()
  let pricer = (base.make_lsm_path_pricer)(
    base.core,
    base.process,
    base.time_grid(),
  )
  base.lsm_path_pricer = Some(pricer)
  let (calibration_source, calibration_grid) = base.path_generator_with_configuration(
    base.calibration_seed,
    base.calibration_brownian_bridge,
  )
  let calibration_statistics = (base.new_statistics)()
  let calibration_simulation = new_path_engine_simulation(
    base.calibration_antithetic_variate,
    false,
    path_source=calibration_source,
    path_pricer=path => pricer.call(path),
    time_grid=calibration_grid,
    calibration_statistics,
  )
  base.current_statistics = Some(calibration_statistics)
  base.simulation = Some(calibration_simulation)
  calibration_simulation.calculate(
    @base.null(),
    base.calibration_samples,
    @base.null(),
  )
  pricer.calibrate()
  base.lsm_path_pricer = Some(pricer)
  base.calculate_mc(
    base.required_tolerance,
    base.required_samples,
    base.max_samples,
  )
  store_path_engine_results(
    base.core.get_results().instrument_results,
    base.active_simulation(),
    base.allows_error_estimate,
  )
}

///|
/// Implements the inherited McSimulation calculation using the current pricer.
pub fn MCLongstaffSchwartzPathEngineBase::calculate_mc(
  self : Self,
  required_tolerance : Double,
  required_samples : Int32,
  max_samples : Int32,
) -> Unit raise {
  require_path_simulation_target(required_tolerance, required_samples)
  let use_control_variate = (self.control_variate_enabled)()
  let (control_value, control_pricer, control_source) = if use_control_variate {
    let value = match self.control_value {
      Some(price) => price()
      None => @base.null()
    }
    @base.ql_require(
      !@base.is_null(value),
      "engine does not provide control-variation price",
    )
    guard self.control_path_pricer is Some(make_pricer) else {
      @base.ql_fail("engine does not provide control-variation path pricer")
    }
    let pricer = make_pricer()
    let source = self.control_path_source.map(make_source => make_source())
    (Some(value), Some(pricer), source)
  } else {
    (None, None, None)
  }
  let (source, grid) = self.path_generator_with_grid()
  let pricer = self.path_pricer()
  let statistics = (self.new_statistics)()
  self.current_statistics = Some(statistics)
  let simulation = new_path_engine_simulation(
    self.antithetic_variate,
    use_control_variate,
    path_source=source,
    path_pricer=pricer,
    time_grid=grid,
    statistics,
    control_path_pricer?=control_pricer,
    control_path_source?=control_source,
    control_pricing_engine?=self.control_pricing_engine,
    control_value?,
  )
  self.simulation = Some(simulation)
  simulation.calculate(required_tolerance, required_samples, max_samples)
}

///|
fn MCLongstaffSchwartzPathEngineBase::active_simulation(
  self : Self,
) -> LongstaffSchwartzPathBasketSimulation raise @base.QlError {
  guard self.simulation is Some(simulation) else {
    @base.ql_fail("simulation not initialized")
  }
  simulation
}

///|
pub fn MCLongstaffSchwartzPathEngineBase::value(
  self : Self,
  tolerance : Double,
  max_samples? : Int32,
  min_samples? : Int32,
) -> Double raise {
  self.active_simulation().value(tolerance, max_samples?, min_samples?)
}

///|
pub fn MCLongstaffSchwartzPathEngineBase::value_with_samples(
  self : Self,
  samples : Int32,
) -> Double raise {
  self.active_simulation().valueWithSamples(samples)
}

///|
pub fn MCLongstaffSchwartzPathEngineBase::error_estimate(
  self : Self,
) -> Double raise {
  self.active_simulation().errorEstimate()
}

///|
pub fn MCLongstaffSchwartzPathEngineBase::sample_accumulator(
  self : Self,
) -> @statistics.Statistics raise {
  let statistics = match self.current_statistics {
    Some(statistics) => statistics
    None => self.active_simulation().sampleAccumulator()
  }
  copy_path_statistics(statistics)
}
