// Ported from QuantLib v1.44 ql/pricingengines/forward/mcforwardeuropeanhestonengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/forward/mcforwardeuropeanhestonengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
pub struct ForwardEuropeanHestonPathPricer {
  priv option_type : @valuation.OptionType
  priv moneyness : Double
  priv reset_index : Int32
  priv discount : Double
}

///|
pub fn ForwardEuropeanHestonPathPricer::new(
  option_type : @valuation.OptionType,
  moneyness : Double,
  reset_index : Int32,
  discount : Double,
) -> Self raise @base.QlError {
  @base.ql_require(moneyness >= 0.0, "moneyness less than zero not allowed")
  { option_type, moneyness, reset_index, discount, }
}

///|
pub fn ForwardEuropeanHestonPathPricer::operator(
  self : Self,
  multi_path : @montecarlo.MultiPath,
) -> Double raise @base.QlError {
  let path = multi_path.at(0)
  @base.ql_require(multi_path.path_size() > 0, "the path cannot be empty")
  discounted_forward_payoff(
    self.option_type,
    self.moneyness,
    self.reset_index,
    self.discount,
    path,
  )
}

///|
pub struct MCForwardEuropeanHestonEngine[Statistics] {
  base : MCForwardVanillaEngineState[@montecarlo.MultiPath, Statistics]
}

///|
pub fn MCForwardEuropeanHestonEngine::new(
  process : @heston_hybrid.HestonProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  control_variate~ : Bool = false,
) -> MCForwardEuropeanHestonEngine[@statistics.Statistics] raise @base.QlError {
  let builder = MakeMCForwardEuropeanHestonEngine::new(process)
  builder.steps = time_steps
  builder.steps_per_year = time_steps_per_year
  builder.antithetic = antithetic_variate
  builder.samples = required_samples
  builder.tolerance = required_tolerance
  builder.max_samples = max_samples
  builder.seed = seed
  builder.control_variate = control_variate
  builder.make_engine()
}

///|
/// Supplies the process, RNG and statistics template specializations.
/// The control factory must price the same vanilla contract as AnalyticHestonEngine.
pub fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  Statistics,
] MCForwardEuropeanHestonEngine::with_policy(
  process : &@processes.StochasticProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  control_variate~ : Bool = false,
  risk_free_rate~ : () -> @observe.Handle[&@yield.YieldTermStructure],
  make_control_engine~ : () -> &@instruments.OneAssetOptionEngine raise,
  policy~ : @montecarlo.MultiVariate[Rng, Generator],
  new_statistics~ : () -> Statistics,
) -> MCForwardEuropeanHestonEngine[Statistics] raise @base.QlError {
  let builder = MakeMCForwardEuropeanHestonEngine::with_policy(
    process,
    policy,
    new_statistics,
    risk_free_rate~,
    make_control_engine~,
  )
  builder.steps = time_steps
  builder.steps_per_year = time_steps_per_year
  builder.antithetic = antithetic_variate
  builder.samples = required_samples
  builder.tolerance = required_tolerance
  builder.max_samples = max_samples
  builder.seed = seed
  builder.control_variate = control_variate
  builder.make_engine()
}

///|
pub fn[Statistics : @statistics.ConvergenceStatisticsBase] MCForwardEuropeanHestonEngine::calculate(
  self : MCForwardEuropeanHestonEngine[Statistics],
) -> Unit raise {
  self.base.calculate_price()
}

///|
pub impl[Statistics] @observe.Observable for MCForwardEuropeanHestonEngine[
  Statistics,
] with fn node(self) {
  @observe.Observable::node(self.base.core)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCForwardEuropeanHestonEngine[
  Statistics,
] with fn reset(self) {
  self.base.core.reset()
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCForwardEuropeanHestonEngine[
  Statistics,
] with fn calculate(self) raise {
  self.calculate()
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @options.ForwardVanillaOptionEngine for MCForwardEuropeanHestonEngine[
  Statistics,
] with fn core(self) {
  self.base.core
}

///|
pub struct MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics] {
  priv process : &@processes.StochasticProcess
  priv risk_free_rate : () -> @observe.Handle[&@yield.YieldTermStructure]
  priv make_control_engine : () -> &@instruments.OneAssetOptionEngine raise
  priv policy : @montecarlo.MultiVariate[Rng, Generator]
  priv new_statistics : () -> Statistics
  priv mut steps : Int32
  priv mut steps_per_year : Int32
  priv mut samples : Int32
  priv mut max_samples : Int32
  priv mut tolerance : Double
  priv mut antithetic : Bool
  priv mut control_variate : Bool
  priv mut seed : UInt64
}

///|
pub fn MakeMCForwardEuropeanHestonEngine::new(
  process : @heston_hybrid.HestonProcess,
) -> MakeMCForwardEuropeanHestonEngine[
  @randomnumbers.PseudoRandom,
  @montecarlo.PseudoRandomRsgType,
  @statistics.Statistics,
] {
  MakeMCForwardEuropeanHestonEngine::with_policy(
    process,
    @montecarlo.MultiVariate::pseudo_random(),
    @statistics.GenericRiskStatistics::new,
    risk_free_rate=() => process.risk_free_rate(),
    make_control_engine=() => {
      let model = @equity_models.HestonModel::new(process)
      @vanilla_heston.AnalyticHestonEngine::new(model)
    },
  )
}

///|
pub fn[Rng, Generator, Statistics] MakeMCForwardEuropeanHestonEngine::with_policy(
  process : &@processes.StochasticProcess,
  policy : @montecarlo.MultiVariate[Rng, Generator],
  new_statistics : () -> Statistics,
  risk_free_rate~ : () -> @observe.Handle[&@yield.YieldTermStructure],
  make_control_engine~ : () -> &@instruments.OneAssetOptionEngine raise,
) -> MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics] {
  {
    process,
    risk_free_rate,
    make_control_engine,
    policy,
    new_statistics,
    steps: @base.null(),
    steps_per_year: @base.null(),
    samples: @base.null(),
    max_samples: @base.null(),
    tolerance: @base.null(),
    antithetic: false,
    control_variate: false,
    seed: 0UL,
  }
}

///|
pub fn[Rng, Generator, Statistics] MakeMCForwardEuropeanHestonEngine::withSteps(
  self : MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics],
  steps : Int32,
) -> MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics] {
  self.steps = steps
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCForwardEuropeanHestonEngine::withStepsPerYear(
  self : MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics],
  steps : Int32,
) -> MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics] {
  self.steps_per_year = steps
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCForwardEuropeanHestonEngine::withSamples(
  self : MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics],
  samples : Int32,
) -> MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.tolerance), "tolerance already set")
  self.samples = samples
  self
}

///|
pub fn[Rng : @montecarlo.MonteCarloRngPolicy, Generator, Statistics] MakeMCForwardEuropeanHestonEngine::withAbsoluteTolerance(
  self : MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics],
  tolerance : Double,
) -> MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.samples), "number of samples already set")
  @base.ql_require(
    self.policy.allows_error_estimate(),
    "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = tolerance
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCForwardEuropeanHestonEngine::withMaxSamples(
  self : MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics],
  samples : Int32,
) -> MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics] {
  self.max_samples = samples
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCForwardEuropeanHestonEngine::withSeed(
  self : MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics],
  seed : UInt64,
) -> MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics] {
  self.seed = seed
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCForwardEuropeanHestonEngine::withAntitheticVariate(
  self : MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics],
  enabled~ : Bool = true,
) -> MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics] {
  self.antithetic = enabled
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCForwardEuropeanHestonEngine::withControlVariate(
  self : MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics],
  enabled~ : Bool = false,
) -> MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics] {
  self.control_variate = enabled
  self
}

///|
/// Converts the builder to a pricing engine.
pub fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  Statistics,
] MakeMCForwardEuropeanHestonEngine::build(
  self : MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics],
) -> MCForwardEuropeanHestonEngine[Statistics] raise @base.QlError {
  check_forward_mc_steps(self.steps, self.steps_per_year)
  self.make_engine()
}

///|
fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  Statistics,
] MakeMCForwardEuropeanHestonEngine::make_engine(
  self : MakeMCForwardEuropeanHestonEngine[Rng, Generator, Statistics],
) -> MCForwardEuropeanHestonEngine[Statistics] raise @base.QlError {
  let process = self.process
  let risk_free_rate = self.risk_free_rate
  let policy = self.policy
  let seed = self.seed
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
      let generator = @montecarlo.MultiPathGenerator::new(
        process, grid, sequence,
      )
      @montecarlo.McPathSource::from_multi_path_generator(generator)
    },
    make_path_pricer=(arguments, grid, reset_index) => {
      let option_type = forward_mc_option_type(arguments)
      let discount = risk_free_rate().get().discount_time(grid.back())
      let pricer = ForwardEuropeanHestonPathPricer::new(
        option_type,
        arguments.moneyness.unwrap_or(@base.null()),
        reset_index,
        discount,
      )
      path => pricer.operator(path)
    },
    make_control_engine=self.make_control_engine,
    control_variate=self.control_variate,
    new_statistics=self.new_statistics,
    allows_error_estimate=policy.allows_error_estimate(),
  )
  { base, }
}

///|
pub fn[Statistics] MCForwardEuropeanHestonEngine::value(
  self : MCForwardEuropeanHestonEngine[Statistics],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
  min_samples~ : Int32 = 1023,
) -> Double raise {
  self.base.value(tolerance, max_samples~, min_samples~)
}

///|
pub fn[Statistics] MCForwardEuropeanHestonEngine::value_with_samples(
  self : MCForwardEuropeanHestonEngine[Statistics],
  samples : Int32,
) -> Double raise {
  self.base.value_with_samples(samples)
}

///|
pub fn[Statistics] MCForwardEuropeanHestonEngine::error_estimate(
  self : MCForwardEuropeanHestonEngine[Statistics],
) -> Double raise {
  self.base.error_estimate()
}

///|
pub fn[Statistics] MCForwardEuropeanHestonEngine::sample_accumulator(
  self : MCForwardEuropeanHestonEngine[Statistics],
) -> Statistics raise {
  self.base.sample_accumulator()
}
