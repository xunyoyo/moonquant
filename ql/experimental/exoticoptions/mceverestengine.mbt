// Ported from QuantLib v1.44 ql/experimental/exoticoptions/mceverestengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/exoticoptions/mceverestengine.cpp.
// Ported from QuantLib v1.44 ql/experimental/exoticoptions/mchimalayaengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/exoticoptions/mcpagodaengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct EverestMultiPathPricer {
  priv notional : Double
  priv guarantee : Double
  priv discount : Double
}

///|
pub fn EverestMultiPathPricer::new(
  notional : Double,
  guarantee : Double,
  discount : Double,
) -> Self {
  { notional, guarantee, discount, }
}

///|
pub fn EverestMultiPathPricer::call(
  self : Self,
  path : @montecarlo.MultiPath,
) -> Double raise @base.QlError {
  // path_size accesses the first path, so check its existence first.
  @base.ql_require(path.asset_number() > 0, "there must be some paths")
  @base.ql_require(path.path_size() > 0, "the path cannot be empty")
  let mut min_yield = path[0].back() / path[0].front() - 1.0
  for j in 1..<path.asset_number() {
    let asset_yield = path[j].back() / path[j].front() - 1.0
    min_yield = @cmp.minimum(min_yield, asset_yield)
  }
  (1.0 + min_yield + self.guarantee) * self.notional * self.discount
}

///|
priv struct ExoticMcConfig {
  mut steps : Int32
  mut steps_per_year : Int32
  mut brownian_bridge : Bool
  mut antithetic : Bool
  mut samples : Int32
  mut tolerance : Double
  mut max_samples : Int32
  mut seed : UInt64
}

///|
fn ExoticMcConfig::new() -> Self {
  {
    steps: @base.null(),
    steps_per_year: @base.null(),
    brownian_bridge: false,
    antithetic: false,
    samples: @base.null(),
    tolerance: @base.null(),
    max_samples: @base.null(),
    seed: 0,
  }
}

///|
fn ExoticMcConfig::set_samples(
  self : Self,
  samples : Int32,
) -> Unit raise @base.QlError {
  @base.ql_require(@base.is_null(self.tolerance), "tolerance already set")
  self.samples = samples
}

///|
fn ExoticMcConfig::set_tolerance(
  self : Self,
  tolerance : Double,
  allows_error_estimate : Bool,
) -> Unit raise @base.QlError {
  @base.ql_require(@base.is_null(self.samples), "number of samples already set")
  @base.ql_require(
    allows_error_estimate, "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = tolerance
}

///|
type ExoticMcSimulation[S] = @framework.McSimulationBase[
  @montecarlo.MultiPath,
  Double,
  S,
]

///|
fn[
  R,
  G : @montecarlo.MonteCarloSequenceGenerator,
  S : @statistics.ConvergenceStatisticsBase,
] exotic_mc_simulation(
  process : @multi.StochasticProcessArray,
  rng : @montecarlo.MultiVariate[R, G],
  grid : @lattice.TimeGrid,
  brownian_bridge : Bool,
  antithetic : Bool,
  seed : UInt64,
  pricer : () -> ((@montecarlo.MultiPath) -> Double raise) raise,
  new_statistics : () -> S,
) -> ExoticMcSimulation[S] raise {
  let sequence = rng.make_sequence_generator(
    process.size() * (grid.size() - 1),
    seed,
  )
  let source = @montecarlo.McPathSource::from_multi_path_generator(
    @montecarlo.MultiPathGenerator::new(
      process,
      grid,
      sequence,
      brownian_bridge~,
    ),
  )
  let path_pricer = pricer()
  @framework.McSimulationBase::new(
    antithetic,
    false,
    path_source=() => source,
    path_pricer=() => path_pricer,
    time_grid=() => grid,
    new_statistics~,
    samples=accumulator => accumulator.samples(),
    mean=accumulator => accumulator.mean(),
    error_estimate=accumulator => accumulator.error_estimate(),
    max_error=error => error,
    accumulate=(accumulator, value, weight) => {
      accumulator.add_sample(value, weight)
    },
  )
}

///|
fn exotic_end_discount(
  process : @multi.StochasticProcessArray,
  arguments : @valuation.OptionArguments,
) -> Double raise @base.QlError {
  let asset = match
    @equity.as_generalized_black_scholes_process(process.process(0)) {
    Some(asset) => asset
    None => @base.ql_fail("Black-Scholes process required")
  }
  let exercise = exotic_exercise(arguments)
  @yield.YieldTermStructure::discount(
    asset.risk_free_rate().get(),
    exercise.last_date(),
  )
}

///|
fn exotic_exercise(
  arguments : @valuation.OptionArguments,
) -> &@valuation.Exercise raise @base.QlError {
  match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("no exercise given")
  }
}

///|
fn exotic_fixing_grid(
  process : @multi.StochasticProcessArray,
  dates : Array[@time.Date],
) -> @lattice.TimeGrid raise @base.QlError {
  let times : Array[Double] = []
  for i, date in dates {
    let t = process.time(date)
    @base.ql_require(t >= 0.0, "seasoned options are not handled")
    if i > 0 {
      @base.ql_require(t > times[i - 1], "fixing dates not sorted")
    }
    times.push(t)
  }
  @lattice.TimeGrid::from_iter(times.iter())
}

///|
pub type MCEverestEnginePathGeneratorType[G] = @montecarlo.MultiVariatePathGeneratorType[
  G,
]

///|
pub type MCEverestEnginePathPricerType = @montecarlo.MultiVariatePathPricerType

///|
/// Default stats_type. For a custom policy the engine returns its type parameter S.
pub type MCEverestEngineStatsType = @statistics.Statistics

///|
pub struct MCEverestEngine[S] {
  priv core : @valuation.GenericEngine[
    EverestOptionArguments,
    EverestOptionResults,
  ]
  priv required_samples : Int32
  priv required_tolerance : Double
  priv max_samples : Int32
  priv allows_error_estimate : Bool
  priv make_simulation : () -> ExoticMcSimulation[S] raise
  priv end_discount : () -> Double raise
  priv mut simulation : ExoticMcSimulation[S]?
}

///|
pub fn MCEverestEngine::new(
  process : @multi.StochasticProcessArray,
  time_steps : Int32,
  time_steps_per_year : Int32,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
) -> Self[@statistics.Statistics] raise @base.QlError {
  MCEverestEngine::with_policies(
    process,
    time_steps,
    time_steps_per_year,
    brownian_bridge,
    antithetic_variate,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    @montecarlo.MultiVariate::pseudo_random(),
    @statistics.Statistics::new,
  )
}

///|
pub fn[
  R : @montecarlo.MonteCarloRngPolicy,
  G : @montecarlo.MonteCarloSequenceGenerator,
  S : @statistics.ConvergenceStatisticsBase,
] MCEverestEngine::with_policies(
  process : @multi.StochasticProcessArray,
  time_steps : Int32,
  time_steps_per_year : Int32,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  rng : @montecarlo.MultiVariate[R, G],
  new_statistics : () -> S,
) -> Self[S] raise @base.QlError {
  let fixed_steps = !@base.is_null(time_steps)
  let yearly_steps = !@base.is_null(time_steps_per_year)
  @base.ql_require(fixed_steps || yearly_steps, "no time steps provided")
  @base.ql_require(
    !(fixed_steps && yearly_steps),
    "both time steps and time steps per year were provided",
  )
  @base.ql_require(
    time_steps != 0,
    "timeSteps must be positive, \{time_steps} not allowed",
  )
  @base.ql_require(
    time_steps_per_year != 0,
    "timeStepsPerYear must be positive, \{time_steps_per_year} not allowed",
  )
  let core = @valuation.GenericEngine::new(
    EverestOptionArguments::new(),
    EverestOptionResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @processes.StochasticProcess::node(process),
  )
  let end_discount : () -> Double raise = fn() raise {
    exotic_end_discount(process, core.get_arguments().base_arguments)
  }
  let make_simulation = fn() -> ExoticMcSimulation[S] raise {
    let arguments = core.get_arguments()
    let residual_time = process.time(
      exotic_exercise(arguments.base_arguments).last_date(),
    )
    let steps = if fixed_steps {
      time_steps
    } else {
      @cmp.maximum(
        (time_steps_per_year.to_double() * residual_time).to_int(),
        1,
      )
    }
    let grid = @lattice.TimeGrid::new(residual_time, steps)
    exotic_mc_simulation(
      process,
      rng,
      grid,
      brownian_bridge,
      antithetic_variate,
      seed,
      () => {
        let pricer = EverestMultiPathPricer::new(
          arguments.notional.unwrap_or(@base.null()),
          arguments.guarantee.unwrap_or(@base.null()),
          end_discount(),
        )
        path => pricer.call(path)
      },
      new_statistics,
    )
  }
  {
    core,
    required_samples,
    required_tolerance,
    max_samples,
    allows_error_estimate: rng.allows_error_estimate(),
    make_simulation,
    end_discount,
    simulation: None,
  }
}

///|
pub fn[S] MCEverestEngine::calculate_mc(
  self : Self[S],
  tolerance : Double,
  samples : Int32,
  max_samples : Int32,
) -> Unit raise {
  @base.ql_require(
    !@base.is_null(tolerance) || !@base.is_null(samples),
    "neither tolerance nor number of samples set",
  )
  let simulation = (self.make_simulation)()
  self.simulation = Some(simulation)
  simulation.calculate(tolerance, samples, max_samples)
}

///|
fn[S] MCEverestEngine::active_simulation(
  self : Self[S],
) -> ExoticMcSimulation[S] raise @base.QlError {
  match self.simulation {
    Some(simulation) => simulation
    None => @base.ql_fail("simulation has not been run yet")
  }
}

///|
pub fn[S : @statistics.ConvergenceStatisticsBase] MCEverestEngine::calculate(
  self : Self[S],
) -> Unit raise {
  self.calculate_mc(
    self.required_tolerance,
    self.required_samples,
    self.max_samples,
  )
  let statistics = self.active_simulation().sampleAccumulator()
  let results = self.core.get_results()
  let value = statistics.mean()
  results.base_results.instrument_results.set_values(
    value~,
    error_estimate?=results.base_results.instrument_results.error_estimate,
    valuation_date?=results.base_results.instrument_results.valuation_date,
  )
  if self.allows_error_estimate {
    results.base_results.instrument_results.set_values(
      value~,
      error_estimate=statistics.error_estimate(),
      valuation_date?=results.base_results.instrument_results.valuation_date,
    )
  }
  results.yield = Some(
    value /
    (
      self.core.get_arguments().notional.unwrap_or(@base.null()) *
      (self.end_discount)()
    ) -
    1.0,
  )
}

///|
pub impl[S] @observe.Observable for MCEverestEngine[S] with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl[S : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCEverestEngine[
  S,
] with fn reset(self) {
  self.core.reset()
}

///|
pub impl[S : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCEverestEngine[
  S,
] with fn calculate(self) raise {
  self.calculate()
}

///|
pub impl[S : @statistics.ConvergenceStatisticsBase] EverestOptionEngine for MCEverestEngine[
  S,
] with fn core(self) {
  self.core
}

///|
pub fn[S] MCEverestEngine::value(
  self : Self[S],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
  min_samples~ : Int32 = 1023,
) -> Double raise {
  self.active_simulation().value(tolerance, max_samples~, min_samples~)
}

///|
pub fn[S] MCEverestEngine::value_with_samples(
  self : Self[S],
  samples : Int32,
) -> Double raise {
  self.active_simulation().valueWithSamples(samples)
}

///|
pub fn[S] MCEverestEngine::error_estimate(self : Self[S]) -> Double raise {
  self.active_simulation().errorEstimate()
}

///|
/// Returns the simulation's accumulator, corresponding to the C++ const reference.
/// Callers should use the returned statistics for queries.
pub fn[S] MCEverestEngine::sample_accumulator(self : Self[S]) -> S raise {
  self.active_simulation().sampleAccumulator()
}

///|
pub struct MakeMCEverestEngine[R, G, S] {
  priv process : @multi.StochasticProcessArray
  priv config : ExoticMcConfig
  priv rng : @montecarlo.MultiVariate[R, G]
  priv new_statistics : () -> S
}

///|
pub fn MakeMCEverestEngine::new(
  process : @multi.StochasticProcessArray,
) -> Self[
  @randomnumbers.PseudoRandom,
  @montecarlo.PseudoRandomRsgType,
  @statistics.Statistics,
] {
  MakeMCEverestEngine::with_policies(
    process,
    @montecarlo.MultiVariate::pseudo_random(),
    @statistics.Statistics::new,
  )
}

///|
pub fn[R, G, S] MakeMCEverestEngine::with_policies(
  process : @multi.StochasticProcessArray,
  rng : @montecarlo.MultiVariate[R, G],
  new_statistics : () -> S,
) -> Self[R, G, S] {
  { process, config: ExoticMcConfig::new(), rng, new_statistics, }
}

///|
pub fn[R, G, S] MakeMCEverestEngine::withSteps(
  self : Self[R, G, S],
  steps : Int32,
) -> Self[R, G, S] {
  self.config.steps = steps
  self
}

///|
pub fn[R, G, S] MakeMCEverestEngine::withStepsPerYear(
  self : Self[R, G, S],
  steps : Int32,
) -> Self[R, G, S] {
  self.config.steps_per_year = steps
  self
}

///|
pub fn[R, G, S] MakeMCEverestEngine::withBrownianBridge(
  self : Self[R, G, S],
  enabled~ : Bool = true,
) -> Self[R, G, S] {
  self.config.brownian_bridge = enabled
  self
}

///|
pub fn[R, G, S] MakeMCEverestEngine::withAntitheticVariate(
  self : Self[R, G, S],
  enabled~ : Bool = true,
) -> Self[R, G, S] {
  self.config.antithetic = enabled
  self
}

///|
pub fn[R, G, S] MakeMCEverestEngine::withSamples(
  self : Self[R, G, S],
  samples : Int32,
) -> Self[R, G, S] raise @base.QlError {
  self.config.set_samples(samples)
  self
}

///|
pub fn[R : @montecarlo.MonteCarloRngPolicy, G, S] MakeMCEverestEngine::withAbsoluteTolerance(
  self : Self[R, G, S],
  tolerance : Double,
) -> Self[R, G, S] raise @base.QlError {
  self.config.set_tolerance(tolerance, self.rng.allows_error_estimate())
  self
}

///|
pub fn[R, G, S] MakeMCEverestEngine::withMaxSamples(
  self : Self[R, G, S],
  samples : Int32,
) -> Self[R, G, S] {
  self.config.max_samples = samples
  self
}

///|
pub fn[R, G, S] MakeMCEverestEngine::withSeed(
  self : Self[R, G, S],
  seed : UInt64,
) -> Self[R, G, S] {
  self.config.seed = seed
  self
}

///|
/// Builds the engine, corresponding to the C++ conversion operator.
pub fn[
  R : @montecarlo.MonteCarloRngPolicy,
  G : @montecarlo.MonteCarloSequenceGenerator,
  S : @statistics.ConvergenceStatisticsBase,
] MakeMCEverestEngine::build(
  self : Self[R, G, S],
) -> MCEverestEngine[S] raise @base.QlError {
  let config = self.config
  @base.ql_require(
    !@base.is_null(config.steps) || !@base.is_null(config.steps_per_year),
    "number of steps not given",
  )
  @base.ql_require(
    @base.is_null(config.steps) || @base.is_null(config.steps_per_year),
    "number of steps overspecified",
  )
  MCEverestEngine::with_policies(
    self.process,
    config.steps,
    config.steps_per_year,
    config.brownian_bridge,
    config.antithetic,
    config.samples,
    config.tolerance,
    config.max_samples,
    config.seed,
    self.rng,
    self.new_statistics,
  )
}
