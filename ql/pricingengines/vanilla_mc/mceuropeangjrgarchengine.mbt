// Ported from QuantLib v1.44 ql/pricingengines/vanilla/mceuropeangjrgarchengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Yee Man Chan

///|
/// Monte Carlo path pricer for a European option under a GJR-GARCH process.
pub struct EuropeanGJRGARCHPathPricer {
  payoff : @instruments.PlainVanillaPayoff
  discount : Double
}

///|
pub fn EuropeanGJRGARCHPathPricer::new(
  option_type : @valuation.OptionType,
  strike : Double,
  discount : Double,
) -> EuropeanGJRGARCHPathPricer raise @base.QlError {
  @base.ql_require(strike >= 0.0, "strike less than zero not allowed")
  {
    payoff: @instruments.PlainVanillaPayoff::new(option_type, strike),
    discount,
  }
}

///|
pub fn EuropeanGJRGARCHPathPricer::operator(
  self : EuropeanGJRGARCHPathPricer,
  multi_path : @montecarlo.MultiPath,
) -> Double raise @base.QlError {
  @base.ql_require(
    multi_path.asset_number() > 0 && multi_path.path_size() > 0,
    "the path cannot be empty",
  )
  @base.ql_wrap(() => {
    @valuation.Payoff::evaluate(self.payoff, multi_path.get(0).back())
  }) *
  self.discount
}

///|
pub struct MCEuropeanGJRGARCHEngine[Statistics] {
  state : MCVanillaEngineState[
    @montecarlo.MultiPath,
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
    Statistics,
  ]
}

///|
fn[R, G : @montecarlo.MonteCarloSequenceGenerator] gjrgarch_path_source(
  policy : @montecarlo.MultiVariate[R, G],
  dimensions : Int32,
  seed : UInt64,
  process : &@processes.StochasticProcess,
  grid : @lattice.TimeGrid,
  _brownian_bridge : Bool,
) -> @montecarlo.McPathSource[@montecarlo.MultiPath] raise {
  let generator = policy.make_sequence_generator(dimensions, seed)
  @montecarlo.McPathSource::from_multi_path_generator(
    @montecarlo.MultiPathGenerator::new(process, grid, generator),
  )
}

///|
fn[Statistics : @statistics.ConvergenceStatisticsBase] gjrgarch_hooks(
  process : @heston.GJRGARCHProcess,
  configuration : MCVanillaEngineBase,
  make_path_source : (
    Int32,
    UInt64,
    &@processes.StochasticProcess,
    @lattice.TimeGrid,
    Bool,
  ) -> @montecarlo.McPathSource[@montecarlo.MultiPath] raise,
  new_statistics : () -> Statistics,
  allows_error_estimate : Bool,
) -> MCVanillaEngineHooks[
  @montecarlo.MultiPath,
  @valuation.OptionArguments,
  Statistics,
] {
  let add_sample : (Statistics, Double, Double) -> Unit raise = fn(
    statistics,
    value,
    weight,
  ) raise {
    @statistics.ConvergenceStatisticsBase::add_sample(statistics, value, weight)
  }
  {
    get_exercise: arguments => arguments.exercise.unwrap(),
    time_grid: None,
    make_path_source,
    path_source: None,
    path_pricer: arguments => {
      guard arguments.payoff is Some(raw) &&
        @instruments.as_plain_vanilla_payoff(raw) is Some(payoff) else {
        @base.ql_fail("non-plain payoff given")
      }
      let grid = configuration.time_grid(arguments.exercise.unwrap())
      let discount = @yield.YieldTermStructure::discount_time(
        process.riskFreeRate().get(),
        grid.back(),
      )
      let pricer = EuropeanGJRGARCHPathPricer::new(
        @instruments.TypePayoff::option_type(payoff),
        @instruments.StrikedTypePayoff::strike(payoff),
        discount,
      )
      path => pricer.operator(path)
    },
    new_statistics,
    samples: @statistics.ConvergenceStatisticsBase::samples,
    mean: @statistics.ConvergenceStatisticsBase::mean,
    error_estimate: @statistics.ConvergenceStatisticsBase::error_estimate,
    accumulate: add_sample,
    allows_error_estimate,
    control_pricing_engine: None,
    control_value: None,
    control_path_pricer: None,
    control_path_source: None,
  }
}

///|
pub fn MCEuropeanGJRGARCHEngine::new(
  process : @heston.GJRGARCHProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
) -> MCEuropeanGJRGARCHEngine[@statistics.Statistics] raise @base.QlError {
  MCEuropeanGJRGARCHEngine::with_policy(
    process,
    time_steps,
    time_steps_per_year,
    antithetic_variate,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    policy=@montecarlo.MultiVariate::pseudo_random(),
    new_statistics=@statistics.Statistics::new,
  )
}

///|
pub fn[
  R : @montecarlo.MonteCarloRngPolicy,
  G : @montecarlo.MonteCarloSequenceGenerator,
  Statistics : @statistics.ConvergenceStatisticsBase,
] MCEuropeanGJRGARCHEngine::with_policy(
  process : @heston.GJRGARCHProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  policy~ : @montecarlo.MultiVariate[R, G],
  new_statistics~ : () -> Statistics,
) -> MCEuropeanGJRGARCHEngine[Statistics] raise @base.QlError {
  let process_ref : &@processes.StochasticProcess = process
  let configuration = MCVanillaEngineBase::new(
    process_ref, time_steps, time_steps_per_year, false, antithetic_variate, false,
    required_samples, required_tolerance, max_samples, seed,
  )
  let core = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  let state = MCVanillaEngineState::for_vanilla_option(
    configuration,
    core,
    gjrgarch_hooks(
      process,
      configuration,
      fn(dimensions, path_seed, stochastic_process, grid, bridge) raise {
        gjrgarch_path_source(
          policy, dimensions, path_seed, stochastic_process, grid, bridge,
        )
      },
      new_statistics,
      policy.allows_error_estimate(),
    ),
  )
  { state, }
}

///|
pub struct MakeMCEuropeanGJRGARCHEngine[R, G, Statistics] {
  process : @heston.GJRGARCHProcess
  mut steps : Int32?
  mut steps_per_year : Int32?
  mut samples : Int32?
  mut tolerance : Double?
  mut max_samples : Int32
  mut seed : UInt64
  mut antithetic_variate : Bool
  policy : @montecarlo.MultiVariate[R, G]
  new_statistics : () -> Statistics
}

///|
pub fn MakeMCEuropeanGJRGARCHEngine::new(
  process : @heston.GJRGARCHProcess,
) -> MakeMCEuropeanGJRGARCHEngine[
  @randomnumbers.PseudoRandom,
  @montecarlo.PseudoRandomRsgType,
  @statistics.Statistics,
] {
  MakeMCEuropeanGJRGARCHEngine::with_policy(
    process,
    @montecarlo.MultiVariate::pseudo_random(),
    @statistics.Statistics::new,
  )
}

///|
pub fn[R, G, Statistics] MakeMCEuropeanGJRGARCHEngine::with_policy(
  process : @heston.GJRGARCHProcess,
  policy : @montecarlo.MultiVariate[R, G],
  new_statistics : () -> Statistics,
) -> MakeMCEuropeanGJRGARCHEngine[R, G, Statistics] {
  {
    process,
    steps: None,
    steps_per_year: None,
    samples: None,
    tolerance: None,
    max_samples: @base.null(),
    seed: 0,
    antithetic_variate: false,
    policy,
    new_statistics,
  }
}

///|
pub fn[R, G, Statistics] MakeMCEuropeanGJRGARCHEngine::withSteps(
  self : MakeMCEuropeanGJRGARCHEngine[R, G, Statistics],
  steps : Int32,
) -> MakeMCEuropeanGJRGARCHEngine[R, G, Statistics] raise @base.QlError {
  @base.ql_require(
    self.steps_per_year is None,
    "number of steps per year already set",
  )
  self.steps = if @base.is_null(steps) { None } else { Some(steps) }
  self
}

///|
pub fn[R, G, Statistics] MakeMCEuropeanGJRGARCHEngine::withStepsPerYear(
  self : MakeMCEuropeanGJRGARCHEngine[R, G, Statistics],
  steps : Int32,
) -> MakeMCEuropeanGJRGARCHEngine[R, G, Statistics] raise @base.QlError {
  @base.ql_require(self.steps is None, "number of steps already set")
  self.steps_per_year = if @base.is_null(steps) { None } else { Some(steps) }
  self
}

///|
pub fn[R, G, Statistics] MakeMCEuropeanGJRGARCHEngine::withSamples(
  self : MakeMCEuropeanGJRGARCHEngine[R, G, Statistics],
  samples : Int32,
) -> MakeMCEuropeanGJRGARCHEngine[R, G, Statistics] raise @base.QlError {
  @base.ql_require(self.tolerance is None, "tolerance already set")
  self.samples = if @base.is_null(samples) { None } else { Some(samples) }
  self
}

///|
pub fn[R : @montecarlo.MonteCarloRngPolicy, G, Statistics] MakeMCEuropeanGJRGARCHEngine::withAbsoluteTolerance(
  self : MakeMCEuropeanGJRGARCHEngine[R, G, Statistics],
  tolerance : Double,
) -> MakeMCEuropeanGJRGARCHEngine[R, G, Statistics] raise @base.QlError {
  @base.ql_require(self.samples is None, "number of samples already set")
  @base.ql_require(
    self.policy.allows_error_estimate(),
    "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = if @base.is_null(tolerance) { None } else { Some(tolerance) }
  self
}

///|
pub fn[R, G, Statistics] MakeMCEuropeanGJRGARCHEngine::withMaxSamples(
  self : MakeMCEuropeanGJRGARCHEngine[R, G, Statistics],
  samples : Int32,
) -> MakeMCEuropeanGJRGARCHEngine[R, G, Statistics] {
  self.max_samples = samples
  self
}

///|
pub fn[R, G, Statistics] MakeMCEuropeanGJRGARCHEngine::withSeed(
  self : MakeMCEuropeanGJRGARCHEngine[R, G, Statistics],
  seed : UInt64,
) -> MakeMCEuropeanGJRGARCHEngine[R, G, Statistics] {
  self.seed = seed
  self
}

///|
pub fn[R, G, Statistics] MakeMCEuropeanGJRGARCHEngine::withAntitheticVariate(
  self : MakeMCEuropeanGJRGARCHEngine[R, G, Statistics],
  enabled~ : Bool = true,
) -> MakeMCEuropeanGJRGARCHEngine[R, G, Statistics] {
  self.antithetic_variate = enabled
  self
}

///|
pub fn[
  R : @montecarlo.MonteCarloRngPolicy,
  G : @montecarlo.MonteCarloSequenceGenerator,
  Statistics : @statistics.ConvergenceStatisticsBase,
] MakeMCEuropeanGJRGARCHEngine::operator(
  self : MakeMCEuropeanGJRGARCHEngine[R, G, Statistics],
) -> MCEuropeanGJRGARCHEngine[Statistics] raise @base.QlError {
  @base.ql_require(
    self.steps is Some(_) || self.steps_per_year is Some(_),
    "number of steps not given",
  )
  MCEuropeanGJRGARCHEngine::with_policy(
    self.process,
    self.steps.unwrap_or(@base.null()),
    self.steps_per_year.unwrap_or(@base.null()),
    self.antithetic_variate,
    self.samples.unwrap_or(@base.null()),
    self.tolerance.unwrap_or(@base.null()),
    self.max_samples,
    self.seed,
    policy=self.policy,
    new_statistics=self.new_statistics,
  )
}

///|
pub impl[Statistics] @observe.Observable for MCEuropeanGJRGARCHEngine[
  Statistics,
] with fn node(self) {
  @observe.Observable::node(self.state)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCEuropeanGJRGARCHEngine[
  Statistics,
] with fn reset(self) {
  @valuation.AbstractPricingEngine::reset(self.state)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCEuropeanGJRGARCHEngine[
  Statistics,
] with fn calculate(self) raise {
  @valuation.AbstractPricingEngine::calculate(self.state)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] MCVanillaEngine for MCEuropeanGJRGARCHEngine[
  Statistics,
] with fn mc_engine(self) {
  self.state
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @instruments.OneAssetOptionEngine for MCEuropeanGJRGARCHEngine[
  Statistics,
] with fn core(self) {
  self.state.core
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCEuropeanGJRGARCHEngine[
  Statistics,
] with fn publish_self(self) {
  @instruments.publish_one_asset_option_engine(self)
}
