// Ported from QuantLib v1.44 ql/pricingengines/basket/mceuropeanbasketengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/basket/mceuropeanbasketengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Neil Firth
// Copyright (C) 2007, 2008 StatPro Italia srl
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003 Neil Firth
// Copyright (C) 2003 Ferdinando Ametrano

///|
pub struct EuropeanMultiPathPricer {
  priv payoff : &@options.BasketPayoff
  priv discount : Double
}

///|
pub fn EuropeanMultiPathPricer::new(
  payoff : &@options.BasketPayoff,
  discount : Double,
) -> Self {
  { payoff, discount, }
}

///|
/// Discounts the basket payoff evaluated at the last node of each path.
pub fn EuropeanMultiPathPricer::call(
  self : Self,
  path : @montecarlo.MultiPath,
) -> Double raise {
  let assets = path.asset_number()
  // MultiPath::path_size reads the first path.
  @base.ql_require(assets > 0, "there must be some paths")
  @base.ql_require(path.path_size() > 0, "the path cannot be empty")
  let prices = @linear_algebra.QlArray::new(assets)
  for i in 0..<assets {
    prices[i] = path[i].back()
  }
  @options.BasketPayoff::evaluate_basket(self.payoff, prices) * self.discount
}

///|
priv struct BasketMcConfig {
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
fn BasketMcConfig::new() -> Self {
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
fn BasketMcConfig::check_factory_steps(self : Self) -> Unit raise @base.QlError {
  let steps_given = !@base.is_null(self.steps)
  let steps_per_year_given = !@base.is_null(self.steps_per_year)
  @base.ql_require(
    steps_given || steps_per_year_given,
    "number of steps not given",
  )
  @base.ql_require(
    !(steps_given && steps_per_year_given),
    "number of steps overspecified",
  )
}

///|
fn BasketMcConfig::set_samples(
  self : Self,
  samples : Int32,
) -> Unit raise @base.QlError {
  @base.ql_require(@base.is_null(self.tolerance), "tolerance already set")
  self.samples = samples
}

///|
fn BasketMcConfig::set_tolerance(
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
type BasketMcSimulation[S] = @framework.McSimulationBase[
  @montecarlo.MultiPath,
  Double,
  S,
]

///|
type BasketEngineCore = @valuation.GenericEngine[
  @options.BasketOptionArguments,
  @instruments.MultiAssetOptionResults,
]

///|
fn basket_engine_core() -> BasketEngineCore {
  @valuation.GenericEngine::new(
    @options.BasketOptionArguments::new(),
    @instruments.MultiAssetOptionResults::new(),
  )
}

///|
fn basket_exercise(
  arguments : @options.BasketOptionArguments,
) -> &@valuation.Exercise raise @base.QlError {
  match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("no exercise given")
  }
}

///|
fn[R, G : @montecarlo.MonteCarloSequenceGenerator] basket_path_source(
  rng : @montecarlo.MultiVariate[R, G],
  process : &@processes.StochasticProcess,
  grid : @lattice.TimeGrid,
  dimension : Int32,
  seed : UInt64,
  brownian_bridge : Bool,
) -> @montecarlo.McPathSource[@montecarlo.MultiPath] raise {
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
/// MCEuropeanBasketEngine::path_generator_type uses the RNG policy's sequence generator.
pub type MCEuropeanBasketEnginePathGeneratorType[G] = @montecarlo.MultiVariatePathGeneratorType[
  G,
]

///|
/// MCEuropeanBasketEngine::path_pricer_type prices a MultiPath in units of currency.
pub type MCEuropeanBasketEnginePathPricerType = @montecarlo.MultiVariatePathPricerType

///|
/// MCEuropeanBasketEngine::stats_type for the default statistics policy.
/// With a custom policy, the engine's type argument S is the stats_type.
pub type MCEuropeanBasketEngineStatsType = @statistics.Statistics

///|
pub struct MCEuropeanBasketEngine[S] {
  priv core : BasketEngineCore
  priv config : BasketMcConfig
  priv allows_error_estimate : Bool
  priv make_simulation : () -> BasketMcSimulation[BasketAccumulator[S]] raise
  priv mut simulation : BasketMcSimulation[BasketAccumulator[S]]?
}

///|
pub fn MCEuropeanBasketEngine::new(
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
  MCEuropeanBasketEngine::with_policies(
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
    @statistics.GenericRiskStatistics::new,
    copy_statistics=copy_basket_statistics,
  )
}

///|
/// The factory supplies fresh, equivalently configured accumulators. By default
/// snapshots replay the accepted weighted samples. A policy can instead supply
/// an independent deep copy to retain its own state and avoid storing history.
pub fn[
  R : @montecarlo.MonteCarloRngPolicy,
  G : @montecarlo.MonteCarloSequenceGenerator,
  S : @statistics.ConvergenceStatisticsBase,
] MCEuropeanBasketEngine::with_policies(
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
  copy_statistics? : (S) -> S raise,
) -> Self[S] raise @base.QlError {
  let fixed_steps = !@base.is_null(time_steps)
  let yearly_steps = !@base.is_null(time_steps_per_year)
  @base.ql_require(fixed_steps || yearly_steps, "no time steps provided")
  @base.ql_require(
    !(fixed_steps && yearly_steps),
    "both time steps and time steps per year were provided",
  )
  @base.ql_require(
    time_steps > 0,
    "timeSteps must be positive, \{time_steps} not allowed",
  )
  @base.ql_require(
    time_steps_per_year > 0,
    "timeStepsPerYear must be positive, \{time_steps_per_year} not allowed",
  )
  let core = basket_engine_core()
  @observe.Observable::node(core).register_with(
    @processes.StochasticProcess::node(process),
  )
  let make_simulation = fn() -> BasketMcSimulation[BasketAccumulator[S]] raise {
    let arguments = core.get_arguments()
    let maturity = basket_exercise(arguments).last_date()
    let residual_time = process.time(maturity)
    let steps = if fixed_steps {
      time_steps
    } else {
      @cmp.maximum(
        (time_steps_per_year.to_double() * residual_time).to_int(),
        1,
      )
    }
    let grid = @lattice.TimeGrid::new(residual_time, steps)
    let source = basket_path_source(
      rng,
      process,
      grid,
      process.size() * (grid.size() - 1),
      seed,
      brownian_bridge,
    )
    let payoff = match arguments.payoff {
      Some(payoff) => payoff
      None => @base.ql_fail("non-basket payoff given")
    }
    let asset = match
      @equity.as_generalized_black_scholes_process(process.process(0)) {
      Some(asset) => asset
      None => @base.ql_fail("Black-Scholes process required")
    }
    let discount = @yield.YieldTermStructure::discount(
      asset.risk_free_rate().get(),
      maturity,
    )
    let pricer = EuropeanMultiPathPricer::new(payoff, discount)
    @framework.McSimulationBase::new(
      antithetic_variate,
      false,
      path_source=() => source,
      path_pricer=() => path => pricer.call(path),
      time_grid=() => grid,
      new_statistics=() => {
        BasketAccumulator::new(new_statistics, copy_statistics)
      },
      samples=accumulator => accumulator.statistics.samples(),
      mean=accumulator => accumulator.statistics.mean(),
      error_estimate=accumulator => accumulator.statistics.error_estimate(),
      max_error=error => error,
      accumulate=(accumulator, value, weight) => accumulator.add(value, weight),
    )
  }
  {
    core,
    config: {
      steps: time_steps,
      steps_per_year: time_steps_per_year,
      brownian_bridge,
      antithetic: antithetic_variate,
      samples: required_samples,
      tolerance: required_tolerance,
      max_samples,
      seed,
    },
    allows_error_estimate: rng.allows_error_estimate(),
    make_simulation,
    simulation: None,
  }
}

///|
pub fn[S] MCEuropeanBasketEngine::calculate_mc(
  self : Self[S],
  required_tolerance : Double,
  required_samples : Int32,
  max_samples : Int32,
) -> Unit raise {
  @base.ql_require(
    !@base.is_null(required_tolerance) || !@base.is_null(required_samples),
    "neither tolerance nor number of samples set",
  )
  let simulation = (self.make_simulation)()
  self.simulation = Some(simulation)
  simulation.calculate(required_tolerance, required_samples, max_samples)
}

///|
fn[S] MCEuropeanBasketEngine::active_simulation(
  self : Self[S],
) -> BasketMcSimulation[BasketAccumulator[S]] raise @base.QlError {
  match self.simulation {
    Some(simulation) => simulation
    None => @base.ql_fail("simulation has not been run yet")
  }
}

///|
pub impl[S] @observe.Observable for MCEuropeanBasketEngine[S] with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl[S : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCEuropeanBasketEngine[
  S,
] with fn reset(self) {
  self.core.reset()
}

///|
pub impl[S : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCEuropeanBasketEngine[
  S,
] with fn calculate(self) raise {
  self.calculate_mc(
    self.config.tolerance,
    self.config.samples,
    self.config.max_samples,
  )
  let accumulator = self.active_simulation().sampleAccumulator()
  let results = self.core.get_results().instrument_results
  let value = accumulator.statistics.mean()
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
  if self.allows_error_estimate {
    results.set_values(
      value~,
      error_estimate=self.error_estimate(),
      valuation_date?=results.valuation_date,
    )
  }
}

///|
pub impl[S : @statistics.ConvergenceStatisticsBase] @options.BasketOptionEngine for MCEuropeanBasketEngine[
  S,
] with fn core(self) {
  self.core
}

///|
pub struct MakeMCEuropeanBasketEngine[R, G, S] {
  priv process : @multi.StochasticProcessArray
  priv config : BasketMcConfig
  priv rng : @montecarlo.MultiVariate[R, G]
  priv new_statistics : () -> S
  priv copy_statistics : ((S) -> S raise)?
}

///|
pub fn MakeMCEuropeanBasketEngine::new(
  process : @multi.StochasticProcessArray,
) -> Self[
  @randomnumbers.PseudoRandom,
  @montecarlo.PseudoRandomRsgType,
  @statistics.Statistics,
] {
  MakeMCEuropeanBasketEngine::with_policies(
    process,
    @montecarlo.MultiVariate::pseudo_random(),
    @statistics.GenericRiskStatistics::new,
    copy_statistics=copy_basket_statistics,
  )
}

///|
/// The factory supplies fresh, equivalently configured accumulators. By default
/// snapshots replay the accepted weighted samples. A policy can instead supply
/// an independent deep copy to retain its own state and avoid storing history.
pub fn[R, G, S] MakeMCEuropeanBasketEngine::with_policies(
  process : @multi.StochasticProcessArray,
  rng : @montecarlo.MultiVariate[R, G],
  new_statistics : () -> S,
  copy_statistics? : (S) -> S raise,
) -> Self[R, G, S] {
  {
    process,
    config: BasketMcConfig::new(),
    rng,
    new_statistics,
    copy_statistics,
  }
}

///|
pub fn[R, G, S] MakeMCEuropeanBasketEngine::withSteps(
  self : Self[R, G, S],
  steps : Int32,
) -> Self[R, G, S] {
  self.config.steps = steps
  self
}

///|
pub fn[R, G, S] MakeMCEuropeanBasketEngine::withStepsPerYear(
  self : Self[R, G, S],
  steps : Int32,
) -> Self[R, G, S] {
  self.config.steps_per_year = steps
  self
}

///|
pub fn[R, G, S] MakeMCEuropeanBasketEngine::withBrownianBridge(
  self : Self[R, G, S],
  enabled~ : Bool = true,
) -> Self[R, G, S] {
  self.config.brownian_bridge = enabled
  self
}

///|
pub fn[R, G, S] MakeMCEuropeanBasketEngine::withAntitheticVariate(
  self : Self[R, G, S],
  enabled~ : Bool = true,
) -> Self[R, G, S] {
  self.config.antithetic = enabled
  self
}

///|
pub fn[R, G, S] MakeMCEuropeanBasketEngine::withSamples(
  self : Self[R, G, S],
  samples : Int32,
) -> Self[R, G, S] raise @base.QlError {
  self.config.set_samples(samples)
  self
}

///|
pub fn[R : @montecarlo.MonteCarloRngPolicy, G, S] MakeMCEuropeanBasketEngine::withAbsoluteTolerance(
  self : Self[R, G, S],
  tolerance : Double,
) -> Self[R, G, S] raise @base.QlError {
  self.config.set_tolerance(tolerance, self.rng.allows_error_estimate())
  self
}

///|
pub fn[R, G, S] MakeMCEuropeanBasketEngine::withMaxSamples(
  self : Self[R, G, S],
  samples : Int32,
) -> Self[R, G, S] {
  self.config.max_samples = samples
  self
}

///|
pub fn[R, G, S] MakeMCEuropeanBasketEngine::withSeed(
  self : Self[R, G, S],
  seed : UInt64,
) -> Self[R, G, S] {
  self.config.seed = seed
  self
}

///|
/// Builds the engine (the C++ conversion operator).
pub fn[
  R : @montecarlo.MonteCarloRngPolicy,
  G : @montecarlo.MonteCarloSequenceGenerator,
  S : @statistics.ConvergenceStatisticsBase,
] MakeMCEuropeanBasketEngine::build(
  self : Self[R, G, S],
) -> MCEuropeanBasketEngine[S] raise @base.QlError {
  let config = self.config
  config.check_factory_steps()
  MCEuropeanBasketEngine::with_policies(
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
    copy_statistics?=self.copy_statistics,
  )
}

///|
pub fn[S] MCEuropeanBasketEngine::value(
  self : Self[S],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
  min_samples~ : Int32 = 1023,
) -> Double raise {
  self.active_simulation().value(tolerance, max_samples~, min_samples~)
}

///|
pub fn[S] MCEuropeanBasketEngine::value_with_samples(
  self : Self[S],
  samples : Int32,
) -> Double raise {
  self.active_simulation().valueWithSamples(samples)
}

///|
pub fn[S] MCEuropeanBasketEngine::error_estimate(
  self : Self[S],
) -> Double raise {
  self.active_simulation().errorEstimate()
}

///|
/// Returns an independent copy of the selected statistics policy (K0033).
pub fn[S] MCEuropeanBasketEngine::sample_accumulator(self : Self[S]) -> S raise {
  let accumulator = self.active_simulation().sampleAccumulator()
  (accumulator.snapshot)()
}

///|
priv struct BasketAccumulator[S] {
  statistics : S
  history : Array[(Double, Double)]?
  snapshot : () -> S raise
}

///|
fn[S : @statistics.ConvergenceStatisticsBase] BasketAccumulator::new(
  new_statistics : () -> S,
  copy_statistics : ((S) -> S raise)?,
) -> Self[S] {
  let statistics = new_statistics()
  match copy_statistics {
    Some(copy) =>
      { statistics, history: None, snapshot: () => copy(statistics), }
    None => {
      let history : Array[(Double, Double)] = []
      {
        statistics,
        history: Some(history),
        snapshot: () => {
          let result = new_statistics()
          for (value, weight) in history {
            result.add_sample(value, weight)
          }
          result
        },
      }
    }
  }
}

///|
fn[S : @statistics.ConvergenceStatisticsBase] BasketAccumulator::add(
  self : Self[S],
  value : Double,
  weight : Double,
) -> Unit raise {
  self.statistics.add_sample(value, weight)
  if self.history is Some(history) {
    history.push((value, weight))
  }
}

///|
/// Both default engines already retain weighted samples. Copy their data on
/// demand so pricing needs no second sample history (K0033).
fn copy_basket_statistics(
  statistics : @statistics.Statistics,
) -> @statistics.Statistics raise {
  let result = @statistics.Statistics::new()
  for (value, weight) in statistics.base_statistics().data() {
    result.add(value, weight~)
  }
  result
}
