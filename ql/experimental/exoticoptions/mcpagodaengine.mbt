// Ported from QuantLib v1.44 ql/experimental/exoticoptions/mcpagodaengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/exoticoptions/mcpagodaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct PagodaMultiPathPricer {
  priv roof : Double
  priv fraction : Double
  priv discount : Double
}

///|
pub fn PagodaMultiPathPricer::new(
  roof : Double,
  fraction : Double,
  discount : Double,
) -> Self {
  { roof, fraction, discount, }
}

///|
pub fn PagodaMultiPathPricer::call(
  self : Self,
  path : @montecarlo.MultiPath,
) -> Double {
  let assets = path.asset_number()
  let steps = path.path_size()
  let mut average_performance = 0.0
  for i in 1..<steps {
    for j in 0..<assets {
      average_performance += path[j].front() *
        (path[j][i] / path[j][i - 1] - 1.0)
    }
  }
  average_performance /= assets.to_double()
  self.discount *
  self.fraction *
  @cmp.maximum(0.0, @cmp.minimum(self.roof, average_performance))
}

///|
pub type MCPagodaEnginePathGeneratorType[G] = @montecarlo.MultiVariatePathGeneratorType[
  G,
]

///|
pub type MCPagodaEnginePathPricerType = @montecarlo.MultiVariatePathPricerType

///|
/// Default stats_type. For a custom policy the engine returns its type parameter S.
pub type MCPagodaEngineStatsType = @statistics.Statistics

///|
pub struct MCPagodaEngine[S] {
  priv core : @valuation.GenericEngine[
    PagodaOptionArguments,
    @instruments.MultiAssetOptionResults,
  ]
  priv required_samples : Int32
  priv required_tolerance : Double
  priv max_samples : Int32
  priv allows_error_estimate : Bool
  priv make_simulation : () -> ExoticMcSimulation[S] raise
  priv mut simulation : ExoticMcSimulation[S]?
}

///|
pub fn MCPagodaEngine::new(
  process : @multi.StochasticProcessArray,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
) -> Self[@statistics.Statistics] raise @base.QlError {
  MCPagodaEngine::with_policies(
    process,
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
] MCPagodaEngine::with_policies(
  process : @multi.StochasticProcessArray,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  rng : @montecarlo.MultiVariate[R, G],
  new_statistics : () -> S,
) -> Self[S] raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    PagodaOptionArguments::new(),
    @instruments.MultiAssetOptionResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @processes.StochasticProcess::node(process),
  )
  let make_simulation = fn() -> ExoticMcSimulation[S] raise {
    let arguments = core.get_arguments()
    let grid = exotic_fixing_grid(process, arguments.fixing_dates)
    exotic_mc_simulation(
      process,
      rng,
      grid,
      brownian_bridge,
      antithetic_variate,
      seed,
      () => {
        let discount = exotic_end_discount(process, arguments.base_arguments)
        let pricer = PagodaMultiPathPricer::new(
          arguments.roof.unwrap_or(@base.null()),
          arguments.fraction.unwrap_or(@base.null()),
          discount,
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
    simulation: None,
  }
}

///|
pub fn[S] MCPagodaEngine::calculate_mc(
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
fn[S] MCPagodaEngine::active_simulation(
  self : Self[S],
) -> ExoticMcSimulation[S] raise @base.QlError {
  match self.simulation {
    Some(simulation) => simulation
    None => @base.ql_fail("simulation has not been run yet")
  }
}

///|
pub fn[S : @statistics.ConvergenceStatisticsBase] MCPagodaEngine::calculate(
  self : Self[S],
) -> Unit raise {
  self.calculate_mc(
    self.required_tolerance,
    self.required_samples,
    self.max_samples,
  )
  let statistics = self.active_simulation().sampleAccumulator()
  let results = self.core.get_results().instrument_results
  let value = statistics.mean()
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
  if self.allows_error_estimate {
    results.set_values(
      value~,
      error_estimate=statistics.error_estimate(),
      valuation_date?=results.valuation_date,
    )
  }
}

///|
pub impl[S] @observe.Observable for MCPagodaEngine[S] with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl[S : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCPagodaEngine[
  S,
] with fn reset(self) {
  self.core.reset()
}

///|
pub impl[S : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCPagodaEngine[
  S,
] with fn calculate(self) raise {
  self.calculate()
}

///|
pub impl[S : @statistics.ConvergenceStatisticsBase] PagodaOptionEngine for MCPagodaEngine[
  S,
] with fn core(self) {
  self.core
}

///|
pub fn[S] MCPagodaEngine::value(
  self : Self[S],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
  min_samples~ : Int32 = 1023,
) -> Double raise {
  self.active_simulation().value(tolerance, max_samples~, min_samples~)
}

///|
pub fn[S] MCPagodaEngine::value_with_samples(
  self : Self[S],
  samples : Int32,
) -> Double raise {
  self.active_simulation().valueWithSamples(samples)
}

///|
pub fn[S] MCPagodaEngine::error_estimate(self : Self[S]) -> Double raise {
  self.active_simulation().errorEstimate()
}

///|
/// Returns the simulation's accumulator, corresponding to the C++ const reference.
/// Callers should use the returned statistics for queries.
pub fn[S] MCPagodaEngine::sample_accumulator(self : Self[S]) -> S raise {
  self.active_simulation().sampleAccumulator()
}

///|
pub struct MakeMCPagodaEngine[R, G, S] {
  priv process : @multi.StochasticProcessArray
  priv config : ExoticMcConfig
  priv rng : @montecarlo.MultiVariate[R, G]
  priv new_statistics : () -> S
}

///|
pub fn MakeMCPagodaEngine::new(
  process : @multi.StochasticProcessArray,
) -> Self[
  @randomnumbers.PseudoRandom,
  @montecarlo.PseudoRandomRsgType,
  @statistics.Statistics,
] {
  MakeMCPagodaEngine::with_policies(
    process,
    @montecarlo.MultiVariate::pseudo_random(),
    @statistics.Statistics::new,
  )
}

///|
pub fn[R, G, S] MakeMCPagodaEngine::with_policies(
  process : @multi.StochasticProcessArray,
  rng : @montecarlo.MultiVariate[R, G],
  new_statistics : () -> S,
) -> Self[R, G, S] {
  { process, config: ExoticMcConfig::new(), rng, new_statistics, }
}

///|
pub fn[R, G, S] MakeMCPagodaEngine::withBrownianBridge(
  self : Self[R, G, S],
  enabled~ : Bool = true,
) -> Self[R, G, S] {
  self.config.brownian_bridge = enabled
  self
}

///|
pub fn[R, G, S] MakeMCPagodaEngine::withAntitheticVariate(
  self : Self[R, G, S],
  enabled~ : Bool = true,
) -> Self[R, G, S] {
  self.config.antithetic = enabled
  self
}

///|
pub fn[R, G, S] MakeMCPagodaEngine::withSamples(
  self : Self[R, G, S],
  samples : Int32,
) -> Self[R, G, S] raise @base.QlError {
  self.config.set_samples(samples)
  self
}

///|
pub fn[R : @montecarlo.MonteCarloRngPolicy, G, S] MakeMCPagodaEngine::withAbsoluteTolerance(
  self : Self[R, G, S],
  tolerance : Double,
) -> Self[R, G, S] raise @base.QlError {
  self.config.set_tolerance(tolerance, self.rng.allows_error_estimate())
  self
}

///|
pub fn[R, G, S] MakeMCPagodaEngine::withMaxSamples(
  self : Self[R, G, S],
  samples : Int32,
) -> Self[R, G, S] {
  self.config.max_samples = samples
  self
}

///|
pub fn[R, G, S] MakeMCPagodaEngine::withSeed(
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
] MakeMCPagodaEngine::build(
  self : Self[R, G, S],
) -> MCPagodaEngine[S] raise @base.QlError {
  let config = self.config
  MCPagodaEngine::with_policies(
    self.process,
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
