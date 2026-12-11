// Ported from QuantLib v1.44 ql/pricingengines/vanilla/mchestonhullwhiteengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/mchestonhullwhiteengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2008 Klaus Spanderen

///|
/// Monte Carlo path pricer for a Heston/Hull-White hybrid process.
pub struct HestonHullWhitePathPricer {
  exercise_time : Double
  payoff : &@valuation.Payoff
  process : @heston.HybridHestonHullWhiteProcess
}

///|
pub fn HestonHullWhitePathPricer::new(
  exercise_time : Double,
  payoff : &@valuation.Payoff,
  process : @heston.HybridHestonHullWhiteProcess,
) -> HestonHullWhitePathPricer {
  { exercise_time, payoff, process, }
}

///|
pub fn HestonHullWhitePathPricer::operator(
  self : HestonHullWhitePathPricer,
  path : @montecarlo.MultiPath,
) -> Double raise {
  @base.ql_require(
    path.asset_number() > 0 && path.path_size() > 0,
    "the path cannot be empty",
  )
  let states = @linear_algebra.QlArray::new(path.asset_number())
  let last = path.path_size() - 1
  for j in 0..<path.asset_number() {
    states[j] = path[j].at(last)
  }
  let discount = 1.0 / self.process.numeraire(self.exercise_time, states)
  @valuation.Payoff::evaluate(self.payoff, states[0]) * discount
}

///|
fn[R, G : @montecarlo.MonteCarloSequenceGenerator] heston_hull_white_path_source(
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
fn heston_hull_white_control_value(
  process : @heston.HybridHestonHullWhiteProcess,
  arguments : @valuation.OptionArguments,
) -> Double raise {
  let heston_process = process.heston_process()
  let hull_white_process = process.hull_white_process()
  let heston_model = @equity_models.HestonModel::new(heston_process)
  let hull_white_model = @onefactormodels.HullWhite::new(
    heston_process.risk_free_rate(),
    a=hull_white_process.a(),
    sigma=hull_white_process.sigma(),
  )
  let engine = @heston_analytic.AnalyticHestonHullWhiteEngine::new(
    heston_model,
    hull_white_model,
    integration_order=144,
  )
  let core = @instruments.OneAssetOptionEngine::core(engine)
  let control_arguments = core.get_arguments()
  control_arguments.set_payoff(arguments.payoff)
  control_arguments.set_exercise(arguments.exercise)
  @valuation.AbstractPricingEngine::calculate(engine)
  @valuation.InstrumentEngineResults::instrument_results(core.get_results()).value.unwrap_or(
    @base.null(),
  )
}

///|
fn[
  R : @montecarlo.MonteCarloRngPolicy,
  G : @montecarlo.MonteCarloSequenceGenerator,
  Statistics : @statistics.ConvergenceStatisticsBase,
] heston_hull_white_hooks(
  process : @heston.HybridHestonHullWhiteProcess,
  configuration : MCVanillaEngineBase,
  policy : @montecarlo.MultiVariate[R, G],
  new_statistics : () -> Statistics,
) -> MCVanillaEngineHooks[
  @montecarlo.MultiPath,
  @valuation.OptionArguments,
  Statistics,
] {
  let get_exercise = fn(
    arguments : @valuation.OptionArguments,
  ) -> &@valuation.Exercise raise {
    guard arguments.exercise is Some(exercise) else {
      @base.ql_fail("exercise not given")
    }
    exercise
  }
  let path_pricer = fn(
    arguments : @valuation.OptionArguments,
  ) -> ((@montecarlo.MultiPath) -> Double raise) raise {
    let exercise = get_exercise(arguments)
    @base.ql_require(
      @valuation.Exercise::type_(exercise) == @valuation.European,
      "only european exercise is supported",
    )
    let exercise_time = process.time(@valuation.Exercise::last_date(exercise))
    guard arguments.payoff is Some(payoff) else {
      @base.ql_fail("payoff not given")
    }
    let pricer = HestonHullWhitePathPricer::new(exercise_time, payoff, process)
    fn(path) -> Double raise { pricer.operator(path) }
  }
  {
    get_exercise,
    time_grid: None,
    make_path_source: fn(
      dimensions,
      path_seed,
      stochastic_process,
      grid,
      bridge,
    ) raise {
      heston_hull_white_path_source(
        policy, dimensions, path_seed, stochastic_process, grid, bridge,
      )
    },
    path_source: None,
    path_pricer,
    new_statistics,
    samples: @statistics.ConvergenceStatisticsBase::samples,
    mean: @statistics.ConvergenceStatisticsBase::mean,
    error_estimate: @statistics.ConvergenceStatisticsBase::error_estimate,
    accumulate: fn(statistics, value, weight) raise {
      @statistics.ConvergenceStatisticsBase::add_sample(
        statistics, value, weight,
      )
    },
    allows_error_estimate: policy.allows_error_estimate(),
    control_pricing_engine: None,
    control_value: Some(fn(arguments : @valuation.OptionArguments) raise {
      heston_hull_white_control_value(process, arguments)
    }),
    control_path_pricer: Some(path_pricer),
    control_path_source: Some(fn(arguments : @valuation.OptionArguments) raise {
      let grid = configuration.time_grid(get_exercise(arguments))
      let process_ref : &@processes.StochasticProcess = @heston.HybridHestonHullWhiteProcess::new(
        process.heston_process(),
        process.hull_white_process(),
        0.0,
        discretization=process.discretization(),
      )
      let dimensions = @processes.StochasticProcess::factors(process_ref) *
        (grid.size() - 1)
      heston_hull_white_path_source(
        policy,
        dimensions,
        configuration.seed(),
        process_ref,
        grid,
        false,
      )
    }),
  }
}

///|
/// Monte Carlo engine for European options under a Heston/Hull-White process.
pub struct MCHestonHullWhiteEngine[Statistics] {
  process : @heston.HybridHestonHullWhiteProcess
  state : MCVanillaEngineState[
    @montecarlo.MultiPath,
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
    Statistics,
  ]
}

///|
pub fn MCHestonHullWhiteEngine::new(
  process : @heston.HybridHestonHullWhiteProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  antithetic_variate : Bool,
  control_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
) -> MCHestonHullWhiteEngine[@statistics.Statistics] raise @base.QlError {
  MCHestonHullWhiteEngine::with_policy(
    process,
    time_steps,
    time_steps_per_year,
    antithetic_variate,
    control_variate,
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
] MCHestonHullWhiteEngine::with_policy(
  process : @heston.HybridHestonHullWhiteProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  antithetic_variate : Bool,
  control_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  policy~ : @montecarlo.MultiVariate[R, G],
  new_statistics~ : () -> Statistics,
) -> MCHestonHullWhiteEngine[Statistics] raise @base.QlError {
  let process_ref : &@processes.StochasticProcess = process
  let configuration = MCVanillaEngineBase::new(
    process_ref, time_steps, time_steps_per_year, false, antithetic_variate, control_variate,
    required_samples, required_tolerance, max_samples, seed,
  )
  let core = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  let state = MCVanillaEngineState::for_vanilla_option(
    configuration,
    core,
    heston_hull_white_hooks(process, configuration, policy, new_statistics),
  )
  { process, state, }
}

///|
pub struct MakeMCHestonHullWhiteEngine[R, G, Statistics] {
  process : @heston.HybridHestonHullWhiteProcess
  mut steps : Int32?
  mut steps_per_year : Int32?
  mut samples : Int32?
  mut tolerance : Double?
  mut max_samples : Int32
  mut seed : UInt64
  mut antithetic_variate : Bool
  mut control_variate : Bool
  policy : @montecarlo.MultiVariate[R, G]
  new_statistics : () -> Statistics
}

///|
pub fn MakeMCHestonHullWhiteEngine::new(
  process : @heston.HybridHestonHullWhiteProcess,
) -> MakeMCHestonHullWhiteEngine[
  @randomnumbers.PseudoRandom,
  @montecarlo.PseudoRandomRsgType,
  @statistics.Statistics,
] {
  MakeMCHestonHullWhiteEngine::with_policy(
    process,
    @montecarlo.MultiVariate::pseudo_random(),
    @statistics.Statistics::new,
  )
}

///|
pub fn[R, G, Statistics] MakeMCHestonHullWhiteEngine::with_policy(
  process : @heston.HybridHestonHullWhiteProcess,
  policy : @montecarlo.MultiVariate[R, G],
  new_statistics : () -> Statistics,
) -> MakeMCHestonHullWhiteEngine[R, G, Statistics] {
  {
    process,
    steps: None,
    steps_per_year: None,
    samples: None,
    tolerance: None,
    max_samples: @base.null(),
    seed: 0,
    antithetic_variate: false,
    control_variate: false,
    policy,
    new_statistics,
  }
}

///|
pub fn[R, G, Statistics] MakeMCHestonHullWhiteEngine::withSteps(
  self : MakeMCHestonHullWhiteEngine[R, G, Statistics],
  steps : Int32,
) -> MakeMCHestonHullWhiteEngine[R, G, Statistics] {
  self.steps = if @base.is_null(steps) { None } else { Some(steps) }
  self
}

///|
pub fn[R, G, Statistics] MakeMCHestonHullWhiteEngine::withStepsPerYear(
  self : MakeMCHestonHullWhiteEngine[R, G, Statistics],
  steps : Int32,
) -> MakeMCHestonHullWhiteEngine[R, G, Statistics] {
  self.steps_per_year = if @base.is_null(steps) { None } else { Some(steps) }
  self
}

///|
pub fn[R, G, Statistics] MakeMCHestonHullWhiteEngine::withAntitheticVariate(
  self : MakeMCHestonHullWhiteEngine[R, G, Statistics],
  enabled~ : Bool = true,
) -> MakeMCHestonHullWhiteEngine[R, G, Statistics] {
  self.antithetic_variate = enabled
  self
}

///|
pub fn[R, G, Statistics] MakeMCHestonHullWhiteEngine::withControlVariate(
  self : MakeMCHestonHullWhiteEngine[R, G, Statistics],
  enabled~ : Bool = true,
) -> MakeMCHestonHullWhiteEngine[R, G, Statistics] {
  self.control_variate = enabled
  self
}

///|
pub fn[R, G, Statistics] MakeMCHestonHullWhiteEngine::withSamples(
  self : MakeMCHestonHullWhiteEngine[R, G, Statistics],
  samples : Int32,
) -> MakeMCHestonHullWhiteEngine[R, G, Statistics] raise @base.QlError {
  @base.ql_require(self.tolerance is None, "tolerance already set")
  self.samples = if @base.is_null(samples) { None } else { Some(samples) }
  self
}

///|
pub fn[R : @montecarlo.MonteCarloRngPolicy, G, Statistics] MakeMCHestonHullWhiteEngine::withAbsoluteTolerance(
  self : MakeMCHestonHullWhiteEngine[R, G, Statistics],
  tolerance : Double,
) -> MakeMCHestonHullWhiteEngine[R, G, Statistics] raise @base.QlError {
  @base.ql_require(self.samples is None, "number of samples already set")
  @base.ql_require(
    self.policy.allows_error_estimate(),
    "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = if @base.is_null(tolerance) { None } else { Some(tolerance) }
  self
}

///|
pub fn[R, G, Statistics] MakeMCHestonHullWhiteEngine::withMaxSamples(
  self : MakeMCHestonHullWhiteEngine[R, G, Statistics],
  samples : Int32,
) -> MakeMCHestonHullWhiteEngine[R, G, Statistics] {
  self.max_samples = samples
  self
}

///|
pub fn[R, G, Statistics] MakeMCHestonHullWhiteEngine::withSeed(
  self : MakeMCHestonHullWhiteEngine[R, G, Statistics],
  seed : UInt64,
) -> MakeMCHestonHullWhiteEngine[R, G, Statistics] {
  self.seed = seed
  self
}

///|
pub fn[
  R : @montecarlo.MonteCarloRngPolicy,
  G : @montecarlo.MonteCarloSequenceGenerator,
  Statistics : @statistics.ConvergenceStatisticsBase,
] MakeMCHestonHullWhiteEngine::operator(
  self : MakeMCHestonHullWhiteEngine[R, G, Statistics],
) -> MCHestonHullWhiteEngine[Statistics] raise @base.QlError {
  @base.ql_require(
    self.steps is Some(_) || self.steps_per_year is Some(_),
    "number of steps not given",
  )
  @base.ql_require(
    self.steps is None || self.steps_per_year is None,
    "number of steps overspecified",
  )
  MCHestonHullWhiteEngine::with_policy(
    self.process,
    self.steps.unwrap_or(@base.null()),
    self.steps_per_year.unwrap_or(@base.null()),
    self.antithetic_variate,
    self.control_variate,
    self.samples.unwrap_or(@base.null()),
    self.tolerance.unwrap_or(@base.null()),
    self.max_samples,
    self.seed,
    policy=self.policy,
    new_statistics=self.new_statistics,
  )
}

///|
pub impl[Statistics] @observe.Observable for MCHestonHullWhiteEngine[Statistics] with fn node(
  self,
) {
  @observe.Observable::node(self.state)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCHestonHullWhiteEngine[
  Statistics,
] with fn reset(self) {
  @valuation.AbstractPricingEngine::reset(self.state)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCHestonHullWhiteEngine[
  Statistics,
] with fn calculate(self) raise {
  @valuation.AbstractPricingEngine::calculate(self.state)
  if self.state.configuration.control_variate() {
    let results = @valuation.InstrumentEngineResults::instrument_results(
      self.state.core.get_results(),
    )
    let value = results.value.unwrap()
    results.set_values(
      value=if value > 0.0 { value } else { 0.0 },
      error_estimate?=results.error_estimate,
      valuation_date?=results.valuation_date,
    )
  }
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] MCVanillaEngine for MCHestonHullWhiteEngine[
  Statistics,
] with fn mc_engine(self) {
  self
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @instruments.OneAssetOptionEngine for MCHestonHullWhiteEngine[
  Statistics,
] with fn core(self) {
  self.state.core
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCHestonHullWhiteEngine[
  Statistics,
] with fn publish_self(self) {
  @instruments.publish_one_asset_option_engine(self)
}
