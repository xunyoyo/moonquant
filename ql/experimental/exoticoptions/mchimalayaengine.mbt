// Ported from QuantLib v1.44 ql/experimental/exoticoptions/mchimalayaengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/exoticoptions/mchimalayaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct HimalayaMultiPathPricer {
  priv payoff : &@valuation.Payoff
  priv discount : Double
}

///|
pub fn HimalayaMultiPathPricer::new(
  payoff : &@valuation.Payoff,
  discount : Double,
) -> Self {
  { payoff, discount, }
}

///|
pub fn HimalayaMultiPathPricer::call(
  self : Self,
  path : @montecarlo.MultiPath,
) -> Double raise {
  let assets = path.asset_number()
  @base.ql_require(assets > 0, "no asset given")
  let nodes = path.path_size()
  let remaining = Array::make(assets, true)
  let mut average_price = 0.0
  for i in 1..<nodes {
    let mut best_price = 0.0
    let mut best_yield = @base.QL_MIN_REAL
    let mut remove_asset = 0
    for j in 0..<assets {
      if remaining[j] {
        let price = path[j][i]
        let asset_yield = price / path[j].front()
        if asset_yield >= best_yield {
          best_price = price
          best_yield = asset_yield
          remove_asset = j
        }
      }
    }
    remaining[remove_asset] = false
    average_price += best_price
  }
  average_price /= @cmp.minimum(nodes - 1, assets).to_double()
  self.payoff.evaluate(average_price) * self.discount
}

///|
pub type MCHimalayaEnginePathGeneratorType[G] = @montecarlo.MultiVariatePathGeneratorType[
  G,
]

///|
pub type MCHimalayaEnginePathPricerType = @montecarlo.MultiVariatePathPricerType

///|
/// Default stats_type. For a custom policy the engine returns its type parameter S.
pub type MCHimalayaEngineStatsType = @statistics.Statistics

///|
pub struct MCHimalayaEngine[S] {
  priv core : @valuation.GenericEngine[
    HimalayaOptionArguments,
    HimalayaOptionResults,
  ]
  priv required_samples : Int32
  priv required_tolerance : Double
  priv max_samples : Int32
  priv allows_error_estimate : Bool
  priv make_simulation : () -> ExoticMcSimulation[S] raise
  priv mut simulation : ExoticMcSimulation[S]?
}

///|
pub fn MCHimalayaEngine::new(
  process : @multi.StochasticProcessArray,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
) -> Self[@statistics.Statistics] raise @base.QlError {
  MCHimalayaEngine::with_policies(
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
] MCHimalayaEngine::with_policies(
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
    HimalayaOptionArguments::new(),
    HimalayaOptionResults::new(),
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
        let payoff = match arguments.base_arguments.payoff {
          Some(payoff) => payoff
          None => @base.ql_fail("no payoff given")
        }
        let pricer = HimalayaMultiPathPricer::new(payoff, discount)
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
pub fn[S] MCHimalayaEngine::calculate_mc(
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
fn[S] MCHimalayaEngine::active_simulation(
  self : Self[S],
) -> ExoticMcSimulation[S] raise @base.QlError {
  match self.simulation {
    Some(simulation) => simulation
    None => @base.ql_fail("simulation has not been run yet")
  }
}

///|
pub fn[S : @statistics.ConvergenceStatisticsBase] MCHimalayaEngine::calculate(
  self : Self[S],
) -> Unit raise {
  self.calculate_mc(
    self.required_tolerance,
    self.required_samples,
    self.max_samples,
  )
  let statistics = self.active_simulation().sampleAccumulator()
  let results = self.core.get_results().base_results.instrument_results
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
pub impl[S] @observe.Observable for MCHimalayaEngine[S] with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl[S : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCHimalayaEngine[
  S,
] with fn reset(self) {
  self.core.reset()
}

///|
pub impl[S : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCHimalayaEngine[
  S,
] with fn calculate(self) raise {
  self.calculate()
}

///|
pub impl[S : @statistics.ConvergenceStatisticsBase] HimalayaOptionEngine for MCHimalayaEngine[
  S,
] with fn core(self) {
  self.core
}

///|
pub fn[S] MCHimalayaEngine::value(
  self : Self[S],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
  min_samples~ : Int32 = 1023,
) -> Double raise {
  self.active_simulation().value(tolerance, max_samples~, min_samples~)
}

///|
pub fn[S] MCHimalayaEngine::value_with_samples(
  self : Self[S],
  samples : Int32,
) -> Double raise {
  self.active_simulation().valueWithSamples(samples)
}

///|
pub fn[S] MCHimalayaEngine::error_estimate(self : Self[S]) -> Double raise {
  self.active_simulation().errorEstimate()
}

///|
/// Returns the simulation's accumulator, corresponding to the C++ const reference.
/// Callers should use the returned statistics for queries.
pub fn[S] MCHimalayaEngine::sample_accumulator(self : Self[S]) -> S raise {
  self.active_simulation().sampleAccumulator()
}

///|
pub struct MakeMCHimalayaEngine[R, G, S] {
  priv process : @multi.StochasticProcessArray
  priv config : ExoticMcConfig
  priv rng : @montecarlo.MultiVariate[R, G]
  priv new_statistics : () -> S
}

///|
pub fn MakeMCHimalayaEngine::new(
  process : @multi.StochasticProcessArray,
) -> Self[
  @randomnumbers.PseudoRandom,
  @montecarlo.PseudoRandomRsgType,
  @statistics.Statistics,
] {
  MakeMCHimalayaEngine::with_policies(
    process,
    @montecarlo.MultiVariate::pseudo_random(),
    @statistics.Statistics::new,
  )
}

///|
pub fn[R, G, S] MakeMCHimalayaEngine::with_policies(
  process : @multi.StochasticProcessArray,
  rng : @montecarlo.MultiVariate[R, G],
  new_statistics : () -> S,
) -> Self[R, G, S] {
  { process, config: ExoticMcConfig::new(), rng, new_statistics, }
}

///|
pub fn[R, G, S] MakeMCHimalayaEngine::withBrownianBridge(
  self : Self[R, G, S],
  enabled~ : Bool = true,
) -> Self[R, G, S] {
  self.config.brownian_bridge = enabled
  self
}

///|
pub fn[R, G, S] MakeMCHimalayaEngine::withAntitheticVariate(
  self : Self[R, G, S],
  enabled~ : Bool = true,
) -> Self[R, G, S] {
  self.config.antithetic = enabled
  self
}

///|
pub fn[R, G, S] MakeMCHimalayaEngine::withSamples(
  self : Self[R, G, S],
  samples : Int32,
) -> Self[R, G, S] raise @base.QlError {
  self.config.set_samples(samples)
  self
}

///|
pub fn[R : @montecarlo.MonteCarloRngPolicy, G, S] MakeMCHimalayaEngine::withAbsoluteTolerance(
  self : Self[R, G, S],
  tolerance : Double,
) -> Self[R, G, S] raise @base.QlError {
  self.config.set_tolerance(tolerance, self.rng.allows_error_estimate())
  self
}

///|
pub fn[R, G, S] MakeMCHimalayaEngine::withMaxSamples(
  self : Self[R, G, S],
  samples : Int32,
) -> Self[R, G, S] {
  self.config.max_samples = samples
  self
}

///|
pub fn[R, G, S] MakeMCHimalayaEngine::withSeed(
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
] MakeMCHimalayaEngine::build(
  self : Self[R, G, S],
) -> MCHimalayaEngine[S] raise @base.QlError {
  let config = self.config
  MCHimalayaEngine::with_policies(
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
