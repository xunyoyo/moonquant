// Ported from QuantLib v1.44 ql/pricingengines/lookback/mclookbackengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/lookback/mclookbackengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Lew Wei Hao

///|
/// The instrument argument type selects the QuantLib path-pricer overload.
pub(open) trait MCLookbackArguments {
  fn create() -> Self
  fn exercise(Self) -> &@valuation.Exercise?
  fn make_path_pricer(Self, @equity.GeneralizedBlackScholesProcess, Double) -> @montecarlo.PathPricer[
    @montecarlo.Path,
  ] raise
}

///|
/// Single-variate Monte Carlo engine for continuous lookback options.
/// The core and configuration correspond to protected QuantLib state.
pub struct MCLookbackEngine[A, S] {
  core : @valuation.GenericEngine[A, @instruments.OneAssetOptionResults]
  process : @equity.GeneralizedBlackScholesProcess
  time_steps : Int32
  time_steps_per_year : Int32
  brownian_bridge : Bool
  antithetic_variate : Bool
  required_samples : Int32
  required_tolerance : Double
  max_samples : Int32
  seed : UInt64
  priv allows_error_estimate : Bool
  priv make_time_grid : ((A) -> @lattice.TimeGrid raise)?
  priv make_path_source : (@lattice.TimeGrid) -> @montecarlo.McPathSource[
    @montecarlo.Path,
  ] raise
  priv make_path_pricer : ((A, @lattice.TimeGrid) -> @montecarlo.PathPricer[
    @montecarlo.Path,
  ] raise)?
  priv new_statistics : () -> S
  priv mut simulation : @framework.McSimulationBase[@montecarlo.Path, Double, S]?
}

///|
/// Constructs an engine with the default pseudo-random and statistics policies.
/// The optional callbacks replace the protected QuantLib hooks.
pub fn[A : MCLookbackArguments] MCLookbackEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  time_grid? : (A) -> @lattice.TimeGrid raise,
  path_generator? : (@lattice.TimeGrid) -> @montecarlo.McPathSource[
    @montecarlo.Path,
  ] raise,
  path_pricer? : (A, @lattice.TimeGrid) -> @montecarlo.PathPricer[
    @montecarlo.Path,
  ] raise,
) -> MCLookbackEngine[A, @statistics.Statistics] raise @base.QlError {
  MCLookbackEngine::with_policy(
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
    time_grid?,
    path_generator?,
    path_pricer?,
  )
}

///|
/// The optional callbacks replace the protected QuantLib hooks (K0016, K0060).
/// Each calculation supplies the same selected grid to both path callbacks.
pub fn[
  A : MCLookbackArguments,
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  S,
] MCLookbackEngine::with_policy(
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
  new_statistics~ : () -> S,
  time_grid? : (A) -> @lattice.TimeGrid raise,
  path_generator? : (@lattice.TimeGrid) -> @montecarlo.McPathSource[
    @montecarlo.Path,
  ] raise,
  path_pricer? : (A, @lattice.TimeGrid) -> @montecarlo.PathPricer[
    @montecarlo.Path,
  ] raise,
) -> MCLookbackEngine[A, S] raise @base.QlError {
  @base.ql_require(
    !@base.is_null(time_steps) || !@base.is_null(time_steps_per_year),
    "no time steps provided",
  )
  @base.ql_require(
    @base.is_null(time_steps) || @base.is_null(time_steps_per_year),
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
  let core = @valuation.GenericEngine::new(
    A::create(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(process),
  )
  let one_dimensional : &@processes.StochasticProcess1D = process
  let process_view = one_dimensional.stochastic_process_1d_as_process()
  let make_path_source = match path_generator {
    Some(make_source) => make_source
    None =>
      grid => {
        let sequence = policy.make_sequence_generator(grid.size() - 1, seed)
        let generator = @montecarlo.PathGenerator::with_time_grid(
          process_view, grid, sequence, brownian_bridge,
        )
        @montecarlo.McPathSource::from_path_generator(generator)
      }
  }
  {
    core,
    process,
    time_steps,
    time_steps_per_year,
    brownian_bridge,
    antithetic_variate,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    allows_error_estimate: policy.allows_error_estimate(),
    make_time_grid: time_grid,
    make_path_source,
    make_path_pricer: path_pricer,
    new_statistics,
    simulation: None,
  }
}

///|
/// Builds the time grid for the current exercise. Protected in QuantLib.
pub fn[A : MCLookbackArguments, S] MCLookbackEngine::time_grid(
  self : MCLookbackEngine[A, S],
) -> @lattice.TimeGrid raise {
  let arguments = self.core.get_arguments()
  if self.make_time_grid is Some(make_grid) {
    return make_grid(arguments)
  }
  let exercise = match A::exercise(arguments) {
    Some(exercise) => exercise
    // D0317: timeGrid dereferences the exercise pointer in QuantLib.
    None => @base.ql_fail("MCLookbackEngine::time_grid: no exercise given")
  }
  let residual_time = @processes.StochasticProcess1D::time(
    self.process,
    @valuation.Exercise::last_date(exercise),
  )
  let steps = if !@base.is_null(self.time_steps) {
    self.time_steps
  } else {
    @core_math.trunc(self.time_steps_per_year.to_double() * residual_time)
    .to_int()
    .max(1)
  }
  @lattice.TimeGrid::new(residual_time, steps)
}

///|
/// Builds a fresh path source. Protected in QuantLib.
pub fn[A : MCLookbackArguments, S] MCLookbackEngine::path_generator(
  self : MCLookbackEngine[A, S],
) -> @montecarlo.McPathSource[@montecarlo.Path] raise {
  (self.make_path_source)(self.time_grid())
}

///|
/// Builds the path pricer for the current arguments. Protected in QuantLib.
pub fn[A : MCLookbackArguments, S] MCLookbackEngine::path_pricer(
  self : MCLookbackEngine[A, S],
) -> @montecarlo.PathPricer[@montecarlo.Path] raise {
  self.path_pricer_on_grid(self.time_grid())
}

///|
fn[A : MCLookbackArguments, S] MCLookbackEngine::path_pricer_on_grid(
  self : MCLookbackEngine[A, S],
  grid : @lattice.TimeGrid,
) -> @montecarlo.PathPricer[@montecarlo.Path] raise {
  let arguments = self.core.get_arguments()
  if self.make_path_pricer is Some(make_pricer) {
    return make_pricer(arguments, grid)
  }
  let discount = @yield.YieldTermStructure::discount_time(
    self.process.risk_free_rate().get(),
    grid.back(),
  )
  A::make_path_pricer(arguments, self.process, discount)
}

///|
pub fn[A : MCLookbackArguments, S : @statistics.ConvergenceStatisticsBase] MCLookbackEngine::calculate(
  self : MCLookbackEngine[A, S],
) -> Unit raise {
  let spot = @processes.StochasticProcess1D::x0(self.process)
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  self.calculate_simulation(
    self.required_tolerance,
    self.required_samples,
    self.max_samples,
  )
  let results = self.core.get_results().instrument_results
  let value = self.sample_accumulator().mean()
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
/// Rebuilds the simulation with explicit sampling parameters, as McSimulation::calculate does.
pub fn[A : MCLookbackArguments, S : @statistics.ConvergenceStatisticsBase] MCLookbackEngine::calculate_simulation(
  self : MCLookbackEngine[A, S],
  tolerance : Double,
  samples : Int32,
  max_samples : Int32,
) -> Unit raise {
  @base.ql_require(
    !@base.is_null(tolerance) || !@base.is_null(samples),
    "neither tolerance nor number of samples set",
  )
  let grid = self.time_grid()
  let source = (self.make_path_source)(grid)
  let pricer = self.path_pricer_on_grid(grid)
  let simulation = @framework.McSimulationBase::new(
    self.antithetic_variate,
    false,
    path_source=() => source,
    path_pricer=() => pricer.price,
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
  )
  self.simulation = Some(simulation)
  simulation.calculate(tolerance, samples, max_samples)
}

///|
fn[A, S] MCLookbackEngine::current_simulation(
  self : MCLookbackEngine[A, S],
) -> @framework.McSimulationBase[@montecarlo.Path, Double, S] raise @base.QlError {
  match self.simulation {
    Some(simulation) => simulation
    None => @base.ql_fail("Monte Carlo model has not been initialized")
  }
}

///|
pub fn[A, S] MCLookbackEngine::value(
  self : MCLookbackEngine[A, S],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
  min_samples~ : Int32 = 1023,
) -> Double raise {
  self.current_simulation().value(tolerance, max_samples~, min_samples~)
}

///|
pub fn[A, S] MCLookbackEngine::value_with_samples(
  self : MCLookbackEngine[A, S],
  samples : Int32,
) -> Double raise {
  self.current_simulation().valueWithSamples(samples)
}

///|
pub fn[A, S] MCLookbackEngine::error_estimate(
  self : MCLookbackEngine[A, S],
) -> Double raise {
  self.current_simulation().errorEstimate()
}

///|
/// Returns a read-only view over the current accumulator (K0033).
pub fn[A, S] MCLookbackEngine::sample_accumulator(
  self : MCLookbackEngine[A, S],
) -> MCLookbackStatisticsView[S] raise {
  { statistics: self.current_simulation().sampleAccumulator(), }
}

///|
pub struct MCLookbackStatisticsView[S] {
  priv statistics : S
}

///|
pub fn[S : @statistics.ConvergenceStatisticsBase] MCLookbackStatisticsView::samples(
  self : Self[S],
) -> Int32 {
  @statistics.ConvergenceStatisticsBase::samples(self.statistics)
}

///|
pub fn[S : @statistics.ConvergenceStatisticsBase] MCLookbackStatisticsView::weight_sum(
  self : Self[S],
) -> Double {
  @statistics.ConvergenceStatisticsBase::weight_sum(self.statistics)
}

///|
pub fn[S : @statistics.ConvergenceStatisticsBase] MCLookbackStatisticsView::mean(
  self : Self[S],
) -> Double raise {
  @statistics.ConvergenceStatisticsBase::mean(self.statistics)
}

///|
pub fn[S : @statistics.ConvergenceStatisticsBase] MCLookbackStatisticsView::variance(
  self : Self[S],
) -> Double raise {
  @statistics.ConvergenceStatisticsBase::variance(self.statistics)
}

///|
pub fn[S : @statistics.ConvergenceStatisticsBase] MCLookbackStatisticsView::standard_deviation(
  self : Self[S],
) -> Double raise {
  @statistics.ConvergenceStatisticsBase::standard_deviation(self.statistics)
}

///|
pub fn[S : @statistics.ConvergenceStatisticsBase] MCLookbackStatisticsView::error_estimate(
  self : Self[S],
) -> Double raise {
  @statistics.ConvergenceStatisticsBase::error_estimate(self.statistics)
}

///|
pub fn[S : @statistics.ConvergenceStatisticsBase] MCLookbackStatisticsView::skewness(
  self : Self[S],
) -> Double raise {
  @statistics.ConvergenceStatisticsBase::skewness(self.statistics)
}

///|
pub fn[S : @statistics.ConvergenceStatisticsBase] MCLookbackStatisticsView::kurtosis(
  self : Self[S],
) -> Double raise {
  @statistics.ConvergenceStatisticsBase::kurtosis(self.statistics)
}

///|
pub fn[S : @statistics.ConvergenceStatisticsBase] MCLookbackStatisticsView::min(
  self : Self[S],
) -> Double raise @base.QlError {
  @statistics.ConvergenceStatisticsBase::min(self.statistics)
}

///|
pub fn[S : @statistics.ConvergenceStatisticsBase] MCLookbackStatisticsView::max(
  self : Self[S],
) -> Double raise @base.QlError {
  @statistics.ConvergenceStatisticsBase::max(self.statistics)
}

///|
pub impl[A, S] @observe.Observable for MCLookbackEngine[A, S] with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl[A : MCLookbackArguments, S : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCLookbackEngine[
  A,
  S,
] with fn reset(self) {
  self.core.reset()
}

///|
pub impl[A : MCLookbackArguments, S : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCLookbackEngine[
  A,
  S,
] with fn calculate(self) raise {
  self.calculate()
}

///|
pub impl[S : @statistics.ConvergenceStatisticsBase] @options.ContinuousFixedLookbackOptionEngine for MCLookbackEngine[
  @options.ContinuousFixedLookbackOptionArguments,
  S,
] with fn core(self) {
  self.core
}

///|
pub impl[S : @statistics.ConvergenceStatisticsBase] @options.ContinuousFloatingLookbackOptionEngine for MCLookbackEngine[
  @options.ContinuousFloatingLookbackOptionArguments,
  S,
] with fn core(self) {
  self.core
}

///|
pub impl[S : @statistics.ConvergenceStatisticsBase] @options.ContinuousPartialFixedLookbackOptionEngine for MCLookbackEngine[
  @options.ContinuousPartialFixedLookbackOptionArguments,
  S,
] with fn core(self) {
  self.core
}

///|
pub impl[S : @statistics.ConvergenceStatisticsBase] @options.ContinuousPartialFloatingLookbackOptionEngine for MCLookbackEngine[
  @options.ContinuousPartialFloatingLookbackOptionArguments,
  S,
] with fn core(self) {
  self.core
}

///|
pub struct MakeMCLookbackEngine[Rng, Generator, S] {
  priv process : @equity.GeneralizedBlackScholesProcess
  priv policy : @montecarlo.SingleVariate[Rng, Generator]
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
pub fn MakeMCLookbackEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> MakeMCLookbackEngine[
  @randomnumbers.PseudoRandom,
  @montecarlo.PseudoRandomRsgType,
  @statistics.Statistics,
] {
  MakeMCLookbackEngine::with_policy(
    process,
    @montecarlo.SingleVariate::pseudo_random(),
    @statistics.GenericRiskStatistics::new,
  )
}

///|
pub fn[Rng, Generator, S] MakeMCLookbackEngine::with_policy(
  process : @equity.GeneralizedBlackScholesProcess,
  policy : @montecarlo.SingleVariate[Rng, Generator],
  new_statistics : () -> S,
) -> MakeMCLookbackEngine[Rng, Generator, S] {
  {
    process,
    policy,
    new_statistics,
    steps: @base.null(),
    steps_per_year: @base.null(),
    brownian_bridge: false,
    antithetic_variate: false,
    samples: @base.null(),
    tolerance: @base.null(),
    max_samples: @base.null(),
    seed: 0UL,
  }
}

///|
pub fn[Rng, Generator, S] MakeMCLookbackEngine::withSteps(
  self : MakeMCLookbackEngine[Rng, Generator, S],
  steps : Int32,
) -> MakeMCLookbackEngine[Rng, Generator, S] {
  self.steps = steps
  self
}

///|
pub fn[Rng, Generator, S] MakeMCLookbackEngine::withStepsPerYear(
  self : MakeMCLookbackEngine[Rng, Generator, S],
  steps : Int32,
) -> MakeMCLookbackEngine[Rng, Generator, S] {
  self.steps_per_year = steps
  self
}

///|
pub fn[Rng, Generator, S] MakeMCLookbackEngine::withBrownianBridge(
  self : MakeMCLookbackEngine[Rng, Generator, S],
  enabled~ : Bool = true,
) -> MakeMCLookbackEngine[Rng, Generator, S] {
  self.brownian_bridge = enabled
  self
}

///|
pub fn[Rng, Generator, S] MakeMCLookbackEngine::withAntitheticVariate(
  self : MakeMCLookbackEngine[Rng, Generator, S],
  enabled~ : Bool = true,
) -> MakeMCLookbackEngine[Rng, Generator, S] {
  self.antithetic_variate = enabled
  self
}

///|
pub fn[Rng, Generator, S] MakeMCLookbackEngine::withSamples(
  self : MakeMCLookbackEngine[Rng, Generator, S],
  samples : Int32,
) -> MakeMCLookbackEngine[Rng, Generator, S] raise @base.QlError {
  @base.ql_require(@base.is_null(self.tolerance), "tolerance already set")
  self.samples = samples
  self
}

///|
pub fn[Rng : @montecarlo.MonteCarloRngPolicy, Generator, S] MakeMCLookbackEngine::withAbsoluteTolerance(
  self : MakeMCLookbackEngine[Rng, Generator, S],
  tolerance : Double,
) -> MakeMCLookbackEngine[Rng, Generator, S] raise @base.QlError {
  @base.ql_require(@base.is_null(self.samples), "number of samples already set")
  @base.ql_require(
    self.policy.allows_error_estimate(),
    "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = tolerance
  self
}

///|
pub fn[Rng, Generator, S] MakeMCLookbackEngine::withMaxSamples(
  self : MakeMCLookbackEngine[Rng, Generator, S],
  samples : Int32,
) -> MakeMCLookbackEngine[Rng, Generator, S] {
  self.max_samples = samples
  self
}

///|
pub fn[Rng, Generator, S] MakeMCLookbackEngine::withSeed(
  self : MakeMCLookbackEngine[Rng, Generator, S],
  seed : UInt64,
) -> MakeMCLookbackEngine[Rng, Generator, S] {
  self.seed = seed
  self
}

///|
/// Converts the factory into the engine selected by the result's argument type.
pub fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  S,
  A : MCLookbackArguments,
] MakeMCLookbackEngine::build(
  self : MakeMCLookbackEngine[Rng, Generator, S],
) -> MCLookbackEngine[A, S] raise @base.QlError {
  @base.ql_require(
    !@base.is_null(self.steps) || !@base.is_null(self.steps_per_year),
    "number of steps not given",
  )
  @base.ql_require(
    @base.is_null(self.steps) || @base.is_null(self.steps_per_year),
    "number of steps overspecified",
  )
  MCLookbackEngine::with_policy(
    self.process,
    self.steps,
    self.steps_per_year,
    self.brownian_bridge,
    self.antithetic_variate,
    self.samples,
    self.tolerance,
    self.max_samples,
    self.seed,
    policy=self.policy,
    new_statistics=self.new_statistics,
  )
}

///|
fn plain_lookback_payoff(
  payoff : &@valuation.Payoff?,
) -> @instruments.PlainVanillaPayoff raise @base.QlError {
  match payoff.bind(@instruments.as_plain_vanilla_payoff) {
    Some(payoff) => payoff
    None => @base.ql_fail("non-plain payoff given")
  }
}

///|
fn floating_lookback_type(
  payoff : &@valuation.Payoff?,
) -> @valuation.OptionType raise @base.QlError {
  match payoff.bind(payoff => @valuation.Payoff::floating_option_type(payoff)) {
    Some(option_type) => option_type
    None => @base.ql_fail("non-floating payoff given")
  }
}

///|
fn lookback_extremum(
  path : @montecarlo.Path,
  first : Int32,
  end : Int32,
  take_maximum : Bool,
) -> Double raise @base.QlError {
  // D0317: the C++ pricers dereference the search result even at path.end().
  @base.ql_require(
    first < path.length(),
    "Monte Carlo lookback path pricer: observation range starts at path.end()",
  )
  let mut extremum = path[first]
  for index in (first + 1)..<end {
    let value = path[index]
    if (take_maximum && extremum < value) || (!take_maximum && value < extremum) {
      extremum = value
    }
  }
  extremum
}

///|
fn fixed_lookback_pricer(
  payoff : @instruments.PlainVanillaPayoff,
  start_time : Double?,
  discount : Double,
) -> @montecarlo.PathPricer[@montecarlo.Path] raise @base.QlError {
  @base.ql_require(
    @instruments.StrikedTypePayoff::strike(payoff) >= 0.0,
    "strike less than zero not allowed",
  )
  let is_call = @instruments.TypePayoff::option_type(payoff) == @valuation.Call
  @montecarlo.PathPricer::new(path => {
    @base.ql_require(!path.empty(), "the path cannot be empty")
    let first = match start_time {
      Some(time) => path.time_grid().closest_index(time) + 1
      None => 1
    }
    let extremum = lookback_extremum(path, first, path.length(), is_call)
    @valuation.Payoff::evaluate(payoff, extremum) * discount
  })
}

///|
fn floating_lookback_pricer(
  option_type : @valuation.OptionType,
  end_time : Double?,
  discount : Double,
) -> @montecarlo.PathPricer[@montecarlo.Path] {
  let payoff = @instruments.FloatingTypePayoff::new(option_type)
  @montecarlo.PathPricer::new(path => {
    @base.ql_require(!path.empty(), "the path cannot be empty")
    let terminal = path.back()
    let end = match end_time {
      Some(time) => path.time_grid().closest_index(time) + 1
      None => path.length()
    }
    // With end index zero, the C++ search returns begin()+1. It is
    // dereferenceable whenever the path contains a first simulated value.
    let strike = lookback_extremum(path, 1, end, option_type == @valuation.Put)
    payoff.evaluate_at(terminal, strike) * discount
  })
}

///|
pub impl MCLookbackArguments for @options.ContinuousFixedLookbackOptionArguments with fn create() {
  @options.ContinuousFixedLookbackOptionArguments::new()
}

///|
pub impl MCLookbackArguments for @options.ContinuousFixedLookbackOptionArguments with fn exercise(
  self,
) {
  self.exercise
}

///|
pub impl MCLookbackArguments for @options.ContinuousFixedLookbackOptionArguments with fn make_path_pricer(
  self,
  _,
  discount,
) raise {
  fixed_lookback_pricer(plain_lookback_payoff(self.payoff), None, discount)
}

///|
pub impl MCLookbackArguments for @options.ContinuousPartialFixedLookbackOptionArguments with fn create() {
  @options.ContinuousPartialFixedLookbackOptionArguments::new()
}

///|
pub impl MCLookbackArguments for @options.ContinuousPartialFixedLookbackOptionArguments with fn exercise(
  self,
) {
  self.exercise
}

///|
pub impl MCLookbackArguments for @options.ContinuousPartialFixedLookbackOptionArguments with fn make_path_pricer(
  self,
  process,
  discount,
) raise {
  let payoff = plain_lookback_payoff(self.payoff)
  let date = self.lookback_period_start.unwrap_or(@base.null())
  let start = @processes.StochasticProcess1D::time(process, date)
  fixed_lookback_pricer(payoff, Some(start), discount)
}

///|
pub impl MCLookbackArguments for @options.ContinuousFloatingLookbackOptionArguments with fn create() {
  @options.ContinuousFloatingLookbackOptionArguments::new()
}

///|
pub impl MCLookbackArguments for @options.ContinuousFloatingLookbackOptionArguments with fn exercise(
  self,
) {
  self.exercise
}

///|
pub impl MCLookbackArguments for @options.ContinuousFloatingLookbackOptionArguments with fn make_path_pricer(
  self,
  _,
  discount,
) raise {
  floating_lookback_pricer(floating_lookback_type(self.payoff), None, discount)
}

///|
pub impl MCLookbackArguments for @options.ContinuousPartialFloatingLookbackOptionArguments with fn create() {
  @options.ContinuousPartialFloatingLookbackOptionArguments::new()
}

///|
pub impl MCLookbackArguments for @options.ContinuousPartialFloatingLookbackOptionArguments with fn exercise(
  self,
) {
  self.exercise
}

///|
pub impl MCLookbackArguments for @options.ContinuousPartialFloatingLookbackOptionArguments with fn make_path_pricer(
  self,
  process,
  discount,
) raise {
  let option_type = floating_lookback_type(self.payoff)
  let date = self.lookback_period_end.unwrap_or(@base.null())
  let end = @processes.StochasticProcess1D::time(process, date)
  floating_lookback_pricer(option_type, Some(end), discount)
}
