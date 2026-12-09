// Ported from QuantLib v1.44 ql/pricingengines/forward/mcforwardeuropeanbsengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/forward/mcforwardeuropeanbsengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
pub struct ForwardEuropeanBSPathPricer {
  priv option_type : @valuation.OptionType
  priv moneyness : Double
  priv reset_index : Int32
  priv discount : Double
}

///|
pub fn ForwardEuropeanBSPathPricer::new(
  option_type : @valuation.OptionType,
  moneyness : Double,
  reset_index : Int32,
  discount : Double,
) -> Self raise @base.QlError {
  @base.ql_require(moneyness >= 0.0, "moneyness less than zero not allowed")
  { option_type, moneyness, reset_index, discount, }
}

///|
pub fn ForwardEuropeanBSPathPricer::operator(
  self : Self,
  path : @montecarlo.Path,
) -> Double raise @base.QlError {
  @base.ql_require(path.length() > 1, "the path cannot be empty")
  discounted_forward_payoff(
    self.option_type,
    self.moneyness,
    self.reset_index,
    self.discount,
    path,
  )
}

///|
fn discounted_forward_payoff(
  option_type : @valuation.OptionType,
  moneyness : Double,
  reset_index : Int32,
  discount : Double,
  path : @montecarlo.Path,
) -> Double raise @base.QlError {
  let strike = path.at(reset_index) * moneyness
  let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
  @base.ql_wrap(() => @valuation.Payoff::evaluate(payoff, path.back())) *
  discount
}

///|
type ForwardMCArguments = @options.ForwardOptionArguments[
  @valuation.OptionArguments,
]

///|
type ForwardMCCore = @valuation.GenericEngine[
  ForwardMCArguments,
  @instruments.OneAssetOptionResults,
]

///|
/// Shared state for the European specializations of MCForwardVanillaEngine.
/// The path and control hooks correspond to protected methods in QuantLib.
pub struct MCForwardVanillaEngineState[PathType, Statistics] {
  core : ForwardMCCore
  priv process : &@processes.StochasticProcess
  priv time_steps : Int32
  priv time_steps_per_year : Int32
  priv antithetic : Bool
  priv control_variate : Bool
  priv required_samples : Int32
  priv required_tolerance : Double
  priv max_samples : Int32
  priv make_path_source : (@lattice.TimeGrid) -> @montecarlo.McPathSource[
    PathType,
  ] raise
  priv make_path_pricer : (ForwardMCArguments, @lattice.TimeGrid, Int32) -> ((
    PathType,
  ) -> Double raise) raise
  priv make_control_engine : (() -> &@instruments.OneAssetOptionEngine raise)?
  priv new_statistics : () -> Statistics
  priv allows_error_estimate : Bool
  priv mut simulation : @framework.McSimulationBase[
    PathType,
    Double,
    Statistics,
  ]?
}

///|
pub fn[PathType, Statistics] MCForwardVanillaEngineState::new(
  process : &@processes.StochasticProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  antithetic : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  make_path_source~ : (@lattice.TimeGrid) -> @montecarlo.McPathSource[PathType] raise,
  make_path_pricer~ : (ForwardMCArguments, @lattice.TimeGrid, Int32) -> ((
    PathType,
  ) -> Double raise) raise,
  make_control_engine? : () -> &@instruments.OneAssetOptionEngine raise,
  control_variate~ : Bool = false,
  new_statistics~ : () -> Statistics,
  allows_error_estimate~ : Bool,
) -> MCForwardVanillaEngineState[PathType, Statistics] raise @base.QlError {
  @base.ql_require(
    !@base.is_null(time_steps) || !@base.is_null(time_steps_per_year),
    "no time steps provided",
  )
  @base.ql_require(
    @base.is_null(time_steps) || @base.is_null(time_steps_per_year),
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
    @options.ForwardOptionArguments::for_vanilla(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(process),
  )
  {
    core,
    process,
    time_steps,
    time_steps_per_year,
    antithetic,
    control_variate,
    required_samples,
    required_tolerance,
    max_samples,
    make_path_source,
    make_path_pricer,
    make_control_engine,
    new_statistics,
    allows_error_estimate,
    simulation: None,
  }
}

///|
fn forward_mc_exercise(
  arguments : ForwardMCArguments,
) -> &@valuation.Exercise raise @base.QlError {
  match arguments.base_arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("no exercise given")
  }
}

///|
fn forward_mc_plain_payoff(
  arguments : ForwardMCArguments,
) -> @instruments.PlainVanillaPayoff raise @base.QlError {
  match
    arguments.base_arguments.payoff.bind(@instruments.as_plain_vanilla_payoff) {
    Some(payoff) => payoff
    None => @base.ql_fail("non-plain payoff given")
  }
}

///|
/// Constructs the time grid containing both reset and expiry. Protected in QuantLib.
pub fn[PathType, Statistics] MCForwardVanillaEngineState::time_grid(
  self : MCForwardVanillaEngineState[PathType, Statistics],
) -> @lattice.TimeGrid raise @base.QlError {
  let (grid, _) = self.grid_and_reset_index()
  grid
}

///|
fn[PathType, Statistics] MCForwardVanillaEngineState::grid_and_reset_index(
  self : MCForwardVanillaEngineState[PathType, Statistics],
) -> (@lattice.TimeGrid, Int32) raise @base.QlError {
  let arguments = self.core.get_arguments()
  let reset_date = match arguments.reset_date {
    Some(date) => date
    None => @base.ql_fail("null reset date given")
  }
  let expiry = @valuation.Exercise::last_date(forward_mc_exercise(arguments))
  let reset_time = @processes.StochasticProcess::time(self.process, reset_date)
  let expiry_time = @processes.StochasticProcess::time(self.process, expiry)
  let steps = if !@base.is_null(self.time_steps) {
    self.time_steps
  } else {
    (self.time_steps_per_year.to_double() * expiry_time).to_int()
  }
  let grid = @lattice.TimeGrid::from_iter_with_steps(
    [reset_time, expiry_time].iter(),
    steps,
  )
  (grid, grid.closest_index(reset_time))
}

///|
/// Builds the regular and antithetic path source. Protected in QuantLib.
pub fn[PathType, Statistics] MCForwardVanillaEngineState::path_generator(
  self : MCForwardVanillaEngineState[PathType, Statistics],
) -> @montecarlo.McPathSource[PathType] raise {
  (self.make_path_source)(self.time_grid())
}

///|
/// Builds the path pricer for the current arguments. Protected in QuantLib.
pub fn[PathType, Statistics] MCForwardVanillaEngineState::path_pricer(
  self : MCForwardVanillaEngineState[PathType, Statistics],
) -> ((PathType) -> Double raise) raise {
  let (grid, reset_index) = self.grid_and_reset_index()
  (self.make_path_pricer)(self.core.get_arguments(), grid, reset_index)
}

///|
/// Creates the control pricing engine when enabled. Protected in QuantLib.
pub fn[PathType, Statistics] MCForwardVanillaEngineState::control_pricing_engine(
  self : MCForwardVanillaEngineState[PathType, Statistics],
) -> &@instruments.OneAssetOptionEngine? raise {
  match self.make_control_engine {
    Some(make_engine) => Some(make_engine())
    None => None
  }
}

///|
/// Prices the corresponding vanilla control option. Protected in QuantLib.
pub fn[PathType, Statistics] MCForwardVanillaEngineState::control_variate_value(
  self : MCForwardVanillaEngineState[PathType, Statistics],
) -> Double raise {
  let engine = match self.control_pricing_engine() {
    Some(engine) => engine
    None =>
      @base.ql_fail("engine does not provide control variation pricing engine")
  }
  let arguments = self.core.get_arguments()
  let payoff = match
    arguments.base_arguments.payoff.bind(@instruments.as_striked_type_payoff) {
    Some(payoff) => payoff
    None => @base.ql_fail("non-plain payoff given")
  }
  let initial_values = @processes.StochasticProcess::initial_values(
    self.process,
  )
  let strike = arguments.moneyness.unwrap_or(@base.null()) * initial_values[0]
  let control_payoff = @instruments.PlainVanillaPayoff::new(
    @instruments.TypePayoff::option_type(payoff),
    strike,
  )
  let core = @instruments.OneAssetOptionEngine::core(engine)
  core.get_arguments().set_payoff(Some(control_payoff))
  core.get_arguments().set_exercise(arguments.base_arguments.exercise)
  @valuation.AbstractPricingEngine::calculate(engine)
  core.get_results().instrument_results.value.unwrap_or(@base.null())
}

///|
/// Builds the path pricer for the control option, whose strike fixes at time zero.
/// Protected in QuantLib.
pub fn[PathType, Statistics] MCForwardVanillaEngineState::control_path_pricer(
  self : MCForwardVanillaEngineState[PathType, Statistics],
) -> ((PathType) -> Double raise)? raise {
  guard self.make_control_engine is Some(_) else { return None }
  Some((self.make_path_pricer)(self.core.get_arguments(), self.time_grid(), 0))
}

///|
/// Rebuilds the model and runs it with explicit sampling parameters.
pub fn[PathType, Statistics : @statistics.ConvergenceStatisticsBase] MCForwardVanillaEngineState::calculate(
  self : MCForwardVanillaEngineState[PathType, Statistics],
  tolerance : Double,
  samples : Int32,
  max_samples : Int32,
) -> Unit raise {
  @base.ql_require(
    !@base.is_null(tolerance) || !@base.is_null(samples),
    "neither tolerance nor number of samples set",
  )
  let (control_value, control_path_pricer) : (
    Double?,
    (() -> (PathType) -> Double raise)?,
  ) = if self.control_variate {
    let value = self.control_variate_value()
    @base.ql_require(
      !@base.is_null(value),
      "engine does not provide control-variation price",
    )
    let pricer = match self.control_path_pricer() {
      Some(pricer) => pricer
      None =>
        @base.ql_fail("engine does not provide control-variation path pricer")
    }
    (Some(value), Some(() => pricer))
  } else {
    (None, None)
  }
  let (grid, reset_index) = self.grid_and_reset_index()
  let source = (self.make_path_source)(grid)
  let pricer = (self.make_path_pricer)(
    self.core.get_arguments(),
    grid,
    reset_index,
  )
  let simulation = @framework.McSimulationBase::new(
    self.antithetic,
    control_value is Some(_),
    path_source=() => source,
    path_pricer=() => pricer,
    time_grid=() => grid,
    new_statistics=self.new_statistics,
    samples=stats => @statistics.ConvergenceStatisticsBase::samples(stats),
    mean=stats => @statistics.ConvergenceStatisticsBase::mean(stats),
    error_estimate=stats => {
      @statistics.ConvergenceStatisticsBase::error_estimate(stats)
    },
    max_error=error => error,
    accumulate=(stats, value, weight) => {
      @statistics.ConvergenceStatisticsBase::add_sample(stats, value, weight)
    },
    control_value?,
    control_path_pricer?,
  )
  self.simulation = Some(simulation)
  simulation.calculate(tolerance, samples, max_samples)
}

///|
fn[PathType, Statistics : @statistics.ConvergenceStatisticsBase] MCForwardVanillaEngineState::calculate_price(
  self : MCForwardVanillaEngineState[PathType, Statistics],
) -> Unit raise {
  self.calculate(
    self.required_tolerance,
    self.required_samples,
    self.max_samples,
  )
  let results = self.core.get_results().instrument_results
  let value = @statistics.ConvergenceStatisticsBase::mean(
    self.sample_accumulator(),
  )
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
fn[PathType, Statistics] MCForwardVanillaEngineState::current_simulation(
  self : MCForwardVanillaEngineState[PathType, Statistics],
) -> @framework.McSimulationBase[PathType, Double, Statistics] raise @base.QlError {
  match self.simulation {
    Some(simulation) => simulation
    None => @base.ql_fail("Monte Carlo model has not been initialized")
  }
}

///|
pub fn[PathType, Statistics] MCForwardVanillaEngineState::value(
  self : MCForwardVanillaEngineState[PathType, Statistics],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
  min_samples~ : Int32 = 1023,
) -> Double raise {
  self.current_simulation().value(tolerance, max_samples~, min_samples~)
}

///|
pub fn[PathType, Statistics] MCForwardVanillaEngineState::value_with_samples(
  self : MCForwardVanillaEngineState[PathType, Statistics],
  samples : Int32,
) -> Double raise {
  self.current_simulation().valueWithSamples(samples)
}

///|
pub fn[PathType, Statistics] MCForwardVanillaEngineState::error_estimate(
  self : MCForwardVanillaEngineState[PathType, Statistics],
) -> Double raise {
  self.current_simulation().errorEstimate()
}

///|
pub fn[PathType, Statistics] MCForwardVanillaEngineState::sample_accumulator(
  self : MCForwardVanillaEngineState[PathType, Statistics],
) -> Statistics raise {
  self.current_simulation().sampleAccumulator()
}

///|
fn check_forward_mc_steps(
  steps : Int32,
  steps_per_year : Int32,
) -> Unit raise @base.QlError {
  @base.ql_require(
    !@base.is_null(steps) || !@base.is_null(steps_per_year),
    "number of steps not given",
  )
  @base.ql_require(
    @base.is_null(steps) || @base.is_null(steps_per_year),
    "number of steps overspecified - set EITHER steps OR stepsPerYear",
  )
}

///|
fn forward_mc_option_type(
  arguments : ForwardMCArguments,
) -> @valuation.OptionType raise @base.QlError {
  let payoff = forward_mc_plain_payoff(arguments)
  @base.ql_require(
    @valuation.Exercise::as_european_exercise(forward_mc_exercise(arguments))
    is Some(_),
    "wrong exercise given",
  )
  @instruments.TypePayoff::option_type(payoff)
}

///|
pub struct MCForwardEuropeanBSEngine[Statistics] {
  base : MCForwardVanillaEngineState[@montecarlo.Path, Statistics]
}

///|
pub fn MCForwardEuropeanBSEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
) -> MCForwardEuropeanBSEngine[@statistics.Statistics] raise @base.QlError {
  MCForwardEuropeanBSEngine::with_policy(
    process,
    time_steps,
    time_steps_per_year,
    brownian_bridge,
    antithetic_variate,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    policy=@montecarlo.SingleVariate::pseudo_random(),
    new_statistics=@statistics.GenericRiskStatistics::new,
  )
}

///|
pub fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  Statistics,
] MCForwardEuropeanBSEngine::with_policy(
  process : @equity.GeneralizedBlackScholesProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  policy~ : @montecarlo.SingleVariate[Rng, Generator],
  new_statistics~ : () -> Statistics,
) -> MCForwardEuropeanBSEngine[Statistics] raise @base.QlError {
  let builder = MakeMCForwardEuropeanBSEngine::with_policy(
    process, policy, new_statistics,
  )
  builder.steps = time_steps
  builder.steps_per_year = time_steps_per_year
  builder.brownian_bridge = brownian_bridge
  builder.antithetic = antithetic_variate
  builder.samples = required_samples
  builder.tolerance = required_tolerance
  builder.max_samples = max_samples
  builder.seed = seed
  builder.make_engine()
}

///|
pub fn[Statistics : @statistics.ConvergenceStatisticsBase] MCForwardEuropeanBSEngine::calculate(
  self : MCForwardEuropeanBSEngine[Statistics],
) -> Unit raise {
  self.base.calculate_price()
}

///|
pub impl[Statistics] @observe.Observable for MCForwardEuropeanBSEngine[
  Statistics,
] with fn node(self) {
  @observe.Observable::node(self.base.core)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCForwardEuropeanBSEngine[
  Statistics,
] with fn reset(self) {
  self.base.core.reset()
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCForwardEuropeanBSEngine[
  Statistics,
] with fn calculate(self) raise {
  self.calculate()
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @options.ForwardVanillaOptionEngine for MCForwardEuropeanBSEngine[
  Statistics,
] with fn core(self) {
  self.base.core
}

///|
pub struct MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics] {
  priv process : @equity.GeneralizedBlackScholesProcess
  priv policy : @montecarlo.SingleVariate[Rng, Generator]
  priv new_statistics : () -> Statistics
  priv mut steps : Int32
  priv mut steps_per_year : Int32
  priv mut samples : Int32
  priv mut max_samples : Int32
  priv mut tolerance : Double
  priv mut brownian_bridge : Bool
  priv mut antithetic : Bool
  priv mut seed : UInt64
}

///|
pub fn MakeMCForwardEuropeanBSEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> MakeMCForwardEuropeanBSEngine[
  @randomnumbers.PseudoRandom,
  @montecarlo.PseudoRandomRsgType,
  @statistics.Statistics,
] {
  MakeMCForwardEuropeanBSEngine::with_policy(
    process,
    @montecarlo.SingleVariate::pseudo_random(),
    @statistics.GenericRiskStatistics::new,
  )
}

///|
pub fn[Rng, Generator, Statistics] MakeMCForwardEuropeanBSEngine::with_policy(
  process : @equity.GeneralizedBlackScholesProcess,
  policy : @montecarlo.SingleVariate[Rng, Generator],
  new_statistics : () -> Statistics,
) -> MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics] {
  {
    process,
    policy,
    new_statistics,
    steps: @base.null(),
    steps_per_year: @base.null(),
    samples: @base.null(),
    max_samples: @base.null(),
    tolerance: @base.null(),
    brownian_bridge: false,
    antithetic: false,
    seed: 0UL,
  }
}

///|
pub fn[Rng, Generator, Statistics] MakeMCForwardEuropeanBSEngine::withSteps(
  self : MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics],
  steps : Int32,
) -> MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics] {
  self.steps = steps
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCForwardEuropeanBSEngine::withStepsPerYear(
  self : MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics],
  steps : Int32,
) -> MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics] {
  self.steps_per_year = steps
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCForwardEuropeanBSEngine::withBrownianBridge(
  self : MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics],
  enabled~ : Bool = false,
) -> MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics] {
  self.brownian_bridge = enabled
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCForwardEuropeanBSEngine::withSamples(
  self : MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics],
  samples : Int32,
) -> MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.tolerance), "tolerance already set")
  self.samples = samples
  self
}

///|
pub fn[Rng : @montecarlo.MonteCarloRngPolicy, Generator, Statistics] MakeMCForwardEuropeanBSEngine::withAbsoluteTolerance(
  self : MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics],
  tolerance : Double,
) -> MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.samples), "number of samples already set")
  @base.ql_require(
    self.policy.allows_error_estimate(),
    "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = tolerance
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCForwardEuropeanBSEngine::withMaxSamples(
  self : MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics],
  samples : Int32,
) -> MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics] {
  self.max_samples = samples
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCForwardEuropeanBSEngine::withSeed(
  self : MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics],
  seed : UInt64,
) -> MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics] {
  self.seed = seed
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCForwardEuropeanBSEngine::withAntitheticVariate(
  self : MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics],
  enabled~ : Bool = true,
) -> MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics] {
  self.antithetic = enabled
  self
}

///|
/// Converts the builder to a pricing engine.
pub fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  Statistics,
] MakeMCForwardEuropeanBSEngine::build(
  self : MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics],
) -> MCForwardEuropeanBSEngine[Statistics] raise @base.QlError {
  check_forward_mc_steps(self.steps, self.steps_per_year)
  self.make_engine()
}

///|
fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  Statistics,
] MakeMCForwardEuropeanBSEngine::make_engine(
  self : MakeMCForwardEuropeanBSEngine[Rng, Generator, Statistics],
) -> MCForwardEuropeanBSEngine[Statistics] raise @base.QlError {
  let one_dimensional : &@processes.StochasticProcess1D = self.process
  let process = one_dimensional.stochastic_process_1d_as_process()
  let market_process = self.process
  let policy = self.policy
  let seed = self.seed
  let brownian_bridge = self.brownian_bridge
  let base = MCForwardVanillaEngineState::new(
    process,
    self.steps,
    self.steps_per_year,
    self.antithetic,
    self.samples,
    self.tolerance,
    self.max_samples,
    make_path_source=grid => {
      let dimensions = @processes.StochasticProcess::factors(process) *
        (grid.size() - 1)
      let sequence = policy.make_sequence_generator(dimensions, seed)
      let generator = @montecarlo.PathGenerator::with_time_grid(
        process, grid, sequence, brownian_bridge,
      )
      @montecarlo.McPathSource::from_path_generator(generator)
    },
    make_path_pricer=(arguments, grid, reset_index) => {
      let option_type = forward_mc_option_type(arguments)
      let discount = market_process
        .risk_free_rate()
        .get()
        .discount_time(grid.back())
      let pricer = ForwardEuropeanBSPathPricer::new(
        option_type,
        arguments.moneyness.unwrap_or(@base.null()),
        reset_index,
        discount,
      )
      path => pricer.operator(path)
    },
    new_statistics=self.new_statistics,
    allows_error_estimate=policy.allows_error_estimate(),
  )
  { base, }
}

///|
pub fn[Statistics] MCForwardEuropeanBSEngine::value(
  self : MCForwardEuropeanBSEngine[Statistics],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
  min_samples~ : Int32 = 1023,
) -> Double raise {
  self.base.value(tolerance, max_samples~, min_samples~)
}

///|
pub fn[Statistics] MCForwardEuropeanBSEngine::value_with_samples(
  self : MCForwardEuropeanBSEngine[Statistics],
  samples : Int32,
) -> Double raise {
  self.base.value_with_samples(samples)
}

///|
pub fn[Statistics] MCForwardEuropeanBSEngine::error_estimate(
  self : MCForwardEuropeanBSEngine[Statistics],
) -> Double raise {
  self.base.error_estimate()
}

///|
pub fn[Statistics] MCForwardEuropeanBSEngine::sample_accumulator(
  self : MCForwardEuropeanBSEngine[Statistics],
) -> Statistics raise {
  self.base.sample_accumulator()
}
