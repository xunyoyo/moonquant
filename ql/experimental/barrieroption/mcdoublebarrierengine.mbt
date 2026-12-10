// Ported from QuantLib v1.44 ql/experimental/barrieroption/mcdoublebarrierengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/barrieroption/mcdoublebarrierengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Lew Wei Hao

///|
/// Monte Carlo path pricer for double knock-in and knock-out options.
pub struct DoubleBarrierPathPricer {
  priv barrier_type : @instruments.DoubleBarrier
  priv barrier_low : Double
  priv barrier_high : Double
  priv rebate : Double
  priv payoff : @instruments.PlainVanillaPayoff
  priv discounts : Array[Double]
}

///|
pub fn DoubleBarrierPathPricer::new(
  barrier_type : @instruments.DoubleBarrier,
  barrier_low : Double,
  barrier_high : Double,
  rebate : Double,
  option_type : @valuation.OptionType,
  strike : Double,
  discounts : Array[Double],
) -> Self raise @base.QlError {
  @base.ql_require(strike >= 0.0, "strike less than zero not allowed")
  @base.ql_require(barrier_low > 0.0, "low barrier less/equal zero not allowed")
  @base.ql_require(
    barrier_high > 0.0,
    "high barrier less/equal zero not allowed",
  )
  {
    barrier_type,
    barrier_low,
    barrier_high,
    rebate,
    payoff: @instruments.PlainVanillaPayoff::new(option_type, strike),
    discounts: discounts.copy(),
  }
}

///|
pub fn DoubleBarrierPathPricer::operator(
  self : Self,
  path : @montecarlo.Path,
) -> Double raise @base.QlError {
  let count = path.length()
  @base.ql_require(count > 1, "the path cannot be empty")
  match self.barrier_type {
    KnockIn | KnockOut => ()
    KIKO | KOKI => return @base.ql_fail("unknown barrier type")
  }
  let hit = for i in 1..<count {
    let price = path[i]
    if price >= self.barrier_high || price <= self.barrier_low {
      break Some(i)
    }
  } nobreak {
    None
  }
  if (self.barrier_type, hit) is (KnockOut, Some(node)) {
    @base.ql_require(
      node < self.discounts.length(),
      "missing discount at barrier hit",
    )
    return self.rebate * self.discounts[node]
  }
  @base.ql_require(!self.discounts.is_empty(), "missing terminal discount")
  let terminal_discount = self.discounts[self.discounts.length() - 1]
  if (self.barrier_type, hit) is (KnockIn, None) {
    self.rebate * terminal_discount
  } else {
    @base.ql_wrap(() => @valuation.Payoff::evaluate(self.payoff, path.back())) *
    terminal_discount
  }
}

///|
pub type MCDoubleBarrierEnginePathGeneratorType[G] = @montecarlo.SingleVariatePathGeneratorType[
  G,
]

///|
pub type MCDoubleBarrierEnginePathPricerType = @montecarlo.SingleVariatePathPricerType

///|
/// Monte Carlo double-barrier option engine with a configurable statistics policy.
pub struct MCDoubleBarrierEngine[S] {
  // The process, simulation configuration and path hooks are protected in C++.
  priv process : @equity.GeneralizedBlackScholesProcess
  priv state : @vanilla_mc.MCVanillaEngineState[
    @montecarlo.Path,
    @options.DoubleBarrierOptionArguments,
    @instruments.OneAssetOptionResults,
    S,
  ]
}

///|
fn double_barrier_mc_exercise(
  arguments : @options.DoubleBarrierOptionArguments,
) -> &@valuation.Exercise raise @base.QlError {
  @base.ql_require(arguments.exercise is Some(_), "no exercise given")
  arguments.exercise.unwrap()
}

///|
fn[R, G : @montecarlo.MonteCarloSequenceGenerator] double_barrier_path_source(
  rng : @montecarlo.SingleVariate[R, G],
  dimensions : Int32,
  seed : UInt64,
  process : &@processes.StochasticProcess,
  grid : @lattice.TimeGrid,
  brownian_bridge : Bool,
) -> @montecarlo.McPathSource[@montecarlo.Path] raise {
  let generator = rng.make_sequence_generator(dimensions, seed)
  @montecarlo.McPathSource::from_path_generator(
    @montecarlo.PathGenerator::with_time_grid(
      process, grid, generator, brownian_bridge,
    ),
  )
}

///|
fn[
  R : @montecarlo.MonteCarloRngPolicy,
  G : @montecarlo.MonteCarloSequenceGenerator,
  S : @statistics.ConvergenceStatisticsBase,
] double_barrier_hooks(
  process : @equity.GeneralizedBlackScholesProcess,
  configuration : @vanilla_mc.MCVanillaEngineBase,
  rng : @montecarlo.SingleVariate[R, G],
  new_statistics : () -> S,
) -> @vanilla_mc.MCVanillaEngineHooks[
  @montecarlo.Path,
  @options.DoubleBarrierOptionArguments,
  S,
] {
  {
    get_exercise: arguments => double_barrier_mc_exercise(arguments),
    make_path_source: (dimensions, seed, process, grid, bridge) => {
      double_barrier_path_source(rng, dimensions, seed, process, grid, bridge)
    },
    path_pricer: arguments => {
      let plain_payoff = match arguments.payoff {
        Some(payoff) => @instruments.as_plain_vanilla_payoff(payoff)
        None => None
      }
      @base.ql_require(plain_payoff is Some(_), "non-plain payoff given")
      let payoff = plain_payoff.unwrap()
      let grid = configuration.time_grid(double_barrier_mc_exercise(arguments))
      let curve = @equity.GeneralizedBlackScholesProcess::risk_free_rate(
        process,
      ).get()
      let discounts = Array::makei(grid.size(), i => {
        @yield.YieldTermStructure::discount_time(curve, grid[i])
      })
      @base.ql_require(
        arguments.barrier_type is Some(_),
        "Invalid barrier type",
      )
      let pricer = DoubleBarrierPathPricer::new(
        arguments.barrier_type.unwrap(),
        arguments.barrier_lo.unwrap_or(@base.null()),
        arguments.barrier_hi.unwrap_or(@base.null()),
        arguments.rebate.unwrap_or(@base.null()),
        @instruments.TypePayoff::option_type(payoff),
        @instruments.StrikedTypePayoff::strike(payoff),
        discounts,
      )
      path => pricer.operator(path)
    },
    new_statistics,
    samples: statistics => statistics.samples(),
    mean: statistics => statistics.mean(),
    error_estimate: statistics => statistics.error_estimate(),
    accumulate: (statistics, value, weight) => {
      statistics.add_sample(value, weight)
    },
    allows_error_estimate: rng.allows_error_estimate(),
    time_grid: None,
    path_source: None,
    control_pricing_engine: None,
    control_value: None,
    control_path_pricer: None,
    control_path_source: None,
  }
}

///|
pub fn MCDoubleBarrierEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
) -> Self[@statistics.Statistics] raise @base.QlError {
  MCDoubleBarrierEngine::with_policies(
    process,
    time_steps,
    time_steps_per_year,
    brownian_bridge,
    antithetic_variate,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    @montecarlo.SingleVariate::pseudo_random(),
    @statistics.GenericRiskStatistics::new,
  )
}

///|
pub fn[
  R : @montecarlo.MonteCarloRngPolicy,
  G : @montecarlo.MonteCarloSequenceGenerator,
  S : @statistics.ConvergenceStatisticsBase,
] MCDoubleBarrierEngine::with_policies(
  process : @equity.GeneralizedBlackScholesProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  rng : @montecarlo.SingleVariate[R, G],
  new_statistics : () -> S,
) -> Self[S] raise @base.QlError {
  let process_1d : &@processes.StochasticProcess1D = process
  let process_view = process_1d.stochastic_process_1d_as_process()
  let configuration = @vanilla_mc.MCVanillaEngineBase::new(
    process_view, time_steps, time_steps_per_year, brownian_bridge, antithetic_variate,
    false, required_samples, required_tolerance, max_samples, seed,
  )
  let core = @valuation.GenericEngine::new(
    @options.DoubleBarrierOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  let state = @vanilla_mc.MCVanillaEngineState::new(
    configuration,
    core,
    double_barrier_hooks(process, configuration, rng, new_statistics),
  )
  { process, state, }
}

///|
pub impl[S] @observe.Observable for MCDoubleBarrierEngine[S] with fn node(self) {
  @observe.Observable::node(self.state)
}

///|
pub impl[S] @valuation.AbstractPricingEngine for MCDoubleBarrierEngine[S] with fn reset(
  self,
) {
  @valuation.AbstractPricingEngine::reset(self.state)
}

///|
pub fn[S] MCDoubleBarrierEngine::calculate(self : Self[S]) -> Unit raise {
  let arguments = @options.DoubleBarrierOptionEngine::core(self).get_arguments()
  @valuation.PricingEngineArguments::validate(arguments)
  let spot = @processes.StochasticProcess1D::x0(self.process)
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  @base.ql_require(
    !@options.double_barrier_triggered(self, spot),
    "barrier touched",
  )
  @valuation.AbstractPricingEngine::calculate(self.state)
}

///|
/// Runs the inherited McSimulation calculation with explicit sampling inputs.
pub fn[S] MCDoubleBarrierEngine::calculate_mc(
  self : Self[S],
  required_tolerance : Double,
  required_samples : Int32,
  max_samples : Int32,
) -> Unit raise {
  self.state.calculate(required_tolerance, required_samples, max_samples)
}

///|
pub fn[S] MCDoubleBarrierEngine::value(
  self : Self[S],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
  min_samples~ : Int32 = 1023,
) -> Double raise {
  self.state.value(tolerance, max_samples~, min_samples~)
}

///|
pub fn[S] MCDoubleBarrierEngine::value_with_samples(
  self : Self[S],
  samples : Int32,
) -> Double raise {
  self.state.value_with_samples(samples)
}

///|
pub fn[S] MCDoubleBarrierEngine::error_estimate(self : Self[S]) -> Double raise {
  self.state.error_estimate()
}

///|
pub fn[S] MCDoubleBarrierEngine::sample_accumulator(self : Self[S]) -> S raise {
  self.state.sample_accumulator()
}

///|
pub impl[S] @valuation.AbstractPricingEngine for MCDoubleBarrierEngine[S] with fn calculate(
  self,
) raise {
  MCDoubleBarrierEngine::calculate(self)
}

///|
pub impl[S] @options.DoubleBarrierOptionEngine for MCDoubleBarrierEngine[S] with fn core(
  self,
) {
  self.state.core
}

///|
/// Mutable fluent builder for a Monte Carlo double-barrier engine.
pub struct MakeMCDoubleBarrierEngine[R, G, S] {
  priv process : @equity.GeneralizedBlackScholesProcess
  priv rng : @montecarlo.SingleVariate[R, G]
  priv new_statistics : () -> S
  priv mut steps : Int32
  priv mut steps_per_year : Int32
  priv mut brownian_bridge : Bool
  priv mut antithetic_variate : Bool
  priv mut samples : Int32
  priv mut tolerance : Double
  priv mut max_samples : Int32
  priv mut seed : UInt64
}

///|
pub fn MakeMCDoubleBarrierEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> Self[
  @randomnumbers.PseudoRandom,
  @montecarlo.PseudoRandomRsgType,
  @statistics.Statistics,
] {
  MakeMCDoubleBarrierEngine::with_policies(
    process,
    @montecarlo.SingleVariate::pseudo_random(),
    @statistics.GenericRiskStatistics::new,
  )
}

///|
pub fn[R, G, S] MakeMCDoubleBarrierEngine::with_policies(
  process : @equity.GeneralizedBlackScholesProcess,
  rng : @montecarlo.SingleVariate[R, G],
  new_statistics : () -> S,
) -> Self[R, G, S] {
  {
    process,
    rng,
    new_statistics,
    steps: @base.null(),
    steps_per_year: @base.null(),
    brownian_bridge: false,
    antithetic_variate: false,
    samples: @base.null(),
    tolerance: @base.null(),
    max_samples: @base.null(),
    seed: 0,
  }
}

///|
pub fn[R, G, S] MakeMCDoubleBarrierEngine::with_steps(
  self : Self[R, G, S],
  steps : Int32,
) -> Self[R, G, S] {
  self.steps = steps
  self
}

///|
pub fn[R, G, S] MakeMCDoubleBarrierEngine::with_steps_per_year(
  self : Self[R, G, S],
  steps : Int32,
) -> Self[R, G, S] {
  self.steps_per_year = steps
  self
}

///|
pub fn[R, G, S] MakeMCDoubleBarrierEngine::with_brownian_bridge(
  self : Self[R, G, S],
  enabled~ : Bool = true,
) -> Self[R, G, S] {
  self.brownian_bridge = enabled
  self
}

///|
pub fn[R, G, S] MakeMCDoubleBarrierEngine::with_antithetic_variate(
  self : Self[R, G, S],
  enabled~ : Bool = true,
) -> Self[R, G, S] {
  self.antithetic_variate = enabled
  self
}

///|
pub fn[R, G, S] MakeMCDoubleBarrierEngine::with_samples(
  self : Self[R, G, S],
  samples : Int32,
) -> Self[R, G, S] raise @base.QlError {
  @base.ql_require(@base.is_null(self.tolerance), "tolerance already set")
  self.samples = samples
  self
}

///|
pub fn[R : @montecarlo.MonteCarloRngPolicy, G, S] MakeMCDoubleBarrierEngine::with_absolute_tolerance(
  self : Self[R, G, S],
  tolerance : Double,
) -> Self[R, G, S] raise @base.QlError {
  @base.ql_require(@base.is_null(self.samples), "number of samples already set")
  @base.ql_require(
    self.rng.allows_error_estimate(),
    "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = tolerance
  self
}

///|
pub fn[R, G, S] MakeMCDoubleBarrierEngine::with_max_samples(
  self : Self[R, G, S],
  samples : Int32,
) -> Self[R, G, S] {
  self.max_samples = samples
  self
}

///|
pub fn[R, G, S] MakeMCDoubleBarrierEngine::with_seed(
  self : Self[R, G, S],
  seed : UInt64,
) -> Self[R, G, S] {
  self.seed = seed
  self
}

///|
pub fn[
  R : @montecarlo.MonteCarloRngPolicy,
  G : @montecarlo.MonteCarloSequenceGenerator,
  S : @statistics.ConvergenceStatisticsBase,
] MakeMCDoubleBarrierEngine::operator(
  self : Self[R, G, S],
) -> MCDoubleBarrierEngine[S] raise @base.QlError {
  @base.ql_require(
    !@base.is_null(self.steps) || !@base.is_null(self.steps_per_year),
    "number of steps not given",
  )
  @base.ql_require(
    @base.is_null(self.steps) || @base.is_null(self.steps_per_year),
    "number of steps overspecified",
  )
  MCDoubleBarrierEngine::with_policies(
    self.process,
    self.steps,
    self.steps_per_year,
    self.brownian_bridge,
    self.antithetic_variate,
    self.samples,
    self.tolerance,
    self.max_samples,
    self.seed,
    self.rng,
    self.new_statistics,
  )
}
