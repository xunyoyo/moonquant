// Ported from QuantLib v1.44 ql/pricingengines/asian/mc_discr_arith_av_price_heston.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/asian/mc_discr_arith_av_price_heston.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2020 Jack Gillett

///|
/// Prices a discrete arithmetic average-price Asian option on the spot path.
pub struct ArithmeticAPOHestonPathPricer {
  priv payoff : @instruments.PlainVanillaPayoff
  priv discount : Double
  priv fixing_indices : Array[Int32]
  priv running_sum : Double
  priv past_fixings : Int32
}

///|
pub fn ArithmeticAPOHestonPathPricer::new(
  option_type : @valuation.OptionType,
  strike : Double,
  discount : Double,
  fixing_indices : Array[Int32],
  running_sum~ : Double = 0.0,
  past_fixings~ : Int32 = 0,
) -> ArithmeticAPOHestonPathPricer raise @base.QlError {
  @base.ql_require(strike >= 0.0, "strike less than zero not allowed")
  {
    payoff: @instruments.PlainVanillaPayoff::new(option_type, strike),
    discount,
    fixing_indices: fixing_indices.copy(),
    running_sum,
    past_fixings,
  }
}

///|
pub fn ArithmeticAPOHestonPathPricer::call(
  self : ArithmeticAPOHestonPathPricer,
  multi_path : @montecarlo.MultiPath,
) -> Double raise {
  @base.ql_require(
    multi_path.asset_number() > 0 && multi_path.path_size() > 0,
    "the path cannot be empty",
  )
  let path = multi_path.at(0)
  let mut sum = self.running_sum
  let fixings = self.past_fixings + self.fixing_indices.length()
  for index in self.fixing_indices {
    sum += path.at(index)
  }
  self.discount *
  @valuation.Payoff::evaluate(self.payoff, sum / fixings.to_double())
}

///|
pub type MCDiscreteArithmeticAPHestonEnginePathGeneratorType[Generator] = @montecarlo.MultiVariatePathGeneratorType[
  Generator,
]

///|
pub type MCDiscreteArithmeticAPHestonEnginePathPricerType = @montecarlo.MultiVariatePathPricerType

///|
pub type MCDiscreteArithmeticAPHestonEngineStatsType = @statistics.Statistics

///|
/// Heston-like process used by the arithmetic Asian engine.
pub(open) trait ArithmeticAsianHestonProcess: @processes.StochasticProcess {
  fn heston_process(Self) -> @heston_hybrid.HestonProcess
}

///|
pub impl ArithmeticAsianHestonProcess for @heston_hybrid.HestonProcess with fn heston_process(
  self,
) {
  self
}

///|
pub impl ArithmeticAsianHestonProcess for @heston_hybrid.BatesProcess with fn heston_process(
  self,
) {
  self.heston
}

///|
/// Heston Monte Carlo engine with optional geometric control variate.
pub struct MCDiscreteArithmeticAPHestonEngine[Statistics] {
  priv base : MCDiscreteAveragingAsianEngineBase[
    @montecarlo.MultiPath,
    Statistics,
  ]
}

///|
pub fn MCDiscreteArithmeticAPHestonEngine::new(
  process : &ArithmeticAsianHestonProcess,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  time_steps~ : Int32 = @base.null(),
  time_steps_per_year~ : Int32 = @base.null(),
  control_variate~ : Bool = false,
) -> MCDiscreteArithmeticAPHestonEngine[@statistics.Statistics] raise @base.QlError {
  MCDiscreteArithmeticAPHestonEngine::with_policy(
    process,
    antithetic_variate,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    time_steps~,
    time_steps_per_year~,
    control_variate~,
    policy=@montecarlo.MultiVariate::pseudo_random(),
    new_statistics=@statistics.GenericRiskStatistics::new,
  )
}

///|
/// When supplied, path_process selects the Heston model for the entire engine.
pub fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  Statistics,
] MCDiscreteArithmeticAPHestonEngine::with_policy(
  process : &ArithmeticAsianHestonProcess,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  time_steps~ : Int32 = @base.null(),
  time_steps_per_year~ : Int32 = @base.null(),
  control_variate~ : Bool = false,
  path_process? : &ArithmeticAsianHestonProcess,
  policy~ : @montecarlo.MultiVariate[Rng, Generator],
  new_statistics~ : () -> Statistics,
) -> MCDiscreteArithmeticAPHestonEngine[Statistics] raise @base.QlError {
  @base.ql_require(
    @base.is_null(time_steps) || @base.is_null(time_steps_per_year),
    "both time steps and time steps per year were provided",
  )
  let model = path_process.unwrap_or(process)
  let base = MCDiscreteAveragingAsianEngineBase::new(
    model,
    brownian_bridge=false,
    antithetic_variate~,
    control_variate~,
    required_samples~,
    required_tolerance~,
    max_samples~,
    seed~,
    time_steps~,
    time_steps_per_year~,
    allows_error_estimate=policy.allows_error_estimate(),
    make_sequence_generator=(dimension, rng_seed) => {
      policy.make_sequence_generator(dimension, rng_seed)
    },
    make_path_source=(simulation_process, grid, generator, bridge) => {
      @montecarlo.McPathSource::from_multi_path_generator(
        @montecarlo.MultiPathGenerator::new(
          simulation_process,
          grid,
          generator,
          brownian_bridge=bridge,
        ),
      )
    },
    path_pricer=(arguments, grid) => {
      let (option_type, strike, discount, indices) = arithmetic_heston_path_inputs(
        model, arguments, grid,
      )
      let pricer = ArithmeticAPOHestonPathPricer::new(
        option_type,
        strike,
        discount,
        indices,
        running_sum=asian_accumulator(arguments.running_accumulator),
        past_fixings=asian_past_fixings(arguments.past_fixings),
      )
      fn(path) raise { pricer.call(path) }
    },
    new_statistics~,
    control_pricing_engine=fn() raise {
      // The analytic engine reads the selected process's Heston parameters.
      Some(
        @experimental_asian.AnalyticDiscreteGeometricAveragePriceAsianHestonEngine::new(
          model.heston_process(),
        ),
      )
    },
    control_path_pricer=fn(arguments, time_grid) raise {
      let (option_type, strike, discount, indices) = arithmetic_heston_path_inputs(
        model,
        arguments,
        time_grid(),
      )
      // The geometric control uses only future observations. The analytic
      // engine likewise ignores the accumulator for arithmetic arguments.
      let pricer = GeometricAPOHestonPathPricer::new(
        option_type, strike, discount, indices,
      )
      fn(path) raise { pricer.call(path) }
    },
  )
  { base, }
}

///|
fn arithmetic_heston_path_inputs(
  process : &ArithmeticAsianHestonProcess,
  arguments : @options.DiscreteAveragingAsianOptionArguments,
  grid : @lattice.TimeGrid,
) -> (@valuation.OptionType, Double, Double, Array[Int32]) raise {
  let fixing_indices = grid
    .mandatory_times()
    .map(time => grid.closest_index(time))
  let payoff = asian_plain_payoff(arguments.payoff)
  let exercise = asian_exercise(arguments.exercise)
  @base.ql_require(
    @valuation.Exercise::as_european_exercise(exercise) is Some(_),
    "wrong exercise given",
  )
  let discount = process
    .heston_process()
    .risk_free_rate()
    .get()
    .discount(exercise.last_date())
  (
    @instruments.TypePayoff::option_type(payoff),
    @instruments.StrikedTypePayoff::strike(payoff),
    discount,
    fixing_indices,
  )
}

///|
pub impl[Statistics] @observe.Observable for MCDiscreteArithmeticAPHestonEngine[
  Statistics,
] with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCDiscreteArithmeticAPHestonEngine[
  Statistics,
] with fn reset(self) {
  @valuation.AbstractPricingEngine::reset(self.base)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCDiscreteArithmeticAPHestonEngine[
  Statistics,
] with fn calculate(self) raise {
  @valuation.AbstractPricingEngine::calculate(self.base)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @options.DiscreteAveragingAsianOptionEngine for MCDiscreteArithmeticAPHestonEngine[
  Statistics,
] with fn core(self) {
  @options.DiscreteAveragingAsianOptionEngine::core(self.base)
}

///|
pub fn[Statistics] MCDiscreteArithmeticAPHestonEngine::value(
  self : MCDiscreteArithmeticAPHestonEngine[Statistics],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
) -> Double raise {
  self.base.value(tolerance, max_samples~)
}

///|
pub fn[Statistics] MCDiscreteArithmeticAPHestonEngine::value_with_samples(
  self : MCDiscreteArithmeticAPHestonEngine[Statistics],
  samples : Int32,
) -> Double raise {
  self.base.value_with_samples(samples)
}

///|
pub fn[Statistics] MCDiscreteArithmeticAPHestonEngine::error_estimate(
  self : MCDiscreteArithmeticAPHestonEngine[Statistics],
) -> Double raise {
  self.base.error_estimate()
}

///|
pub fn[Statistics] MCDiscreteArithmeticAPHestonEngine::sample_accumulator(
  self : MCDiscreteArithmeticAPHestonEngine[Statistics],
) -> Statistics raise {
  self.base.sample_accumulator()
}

///|
/// Exposes the inherited Monte Carlo sampling API.
pub fn[Statistics] MCDiscreteArithmeticAPHestonEngine::simulation(
  self : MCDiscreteArithmeticAPHestonEngine[Statistics],
) -> MCDiscreteAsianSimulation[@montecarlo.MultiPath, Statistics] {
  self.base.simulation()
}

///|
pub struct MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics] {
  priv process : &ArithmeticAsianHestonProcess
  priv mut antithetic : Bool
  priv mut control_variate : Bool
  priv mut samples : Int32
  priv mut max_samples : Int32
  priv mut tolerance : Double
  priv mut seed : UInt64
  priv mut steps : Int32
  priv mut steps_per_year : Int32
  priv policy : @montecarlo.MultiVariate[Rng, Generator]
  priv new_statistics : () -> Statistics
}

///|
pub fn MakeMCDiscreteArithmeticAPHestonEngine::new(
  process : &ArithmeticAsianHestonProcess,
) -> MakeMCDiscreteArithmeticAPHestonEngine[
  @randomnumbers.PseudoRandom,
  @montecarlo.PseudoRandomRsgType,
  @statistics.Statistics,
] {
  MakeMCDiscreteArithmeticAPHestonEngine::with_policy(
    process,
    @montecarlo.MultiVariate::pseudo_random(),
    @statistics.GenericRiskStatistics::new,
  )
}

///|
/// When supplied, path_process selects the Heston model for the entire engine.
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticAPHestonEngine::with_policy(
  process : &ArithmeticAsianHestonProcess,
  policy : @montecarlo.MultiVariate[Rng, Generator],
  new_statistics : () -> Statistics,
  path_process? : &ArithmeticAsianHestonProcess,
) -> MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics] {
  {
    process: path_process.unwrap_or(process),
    policy,
    new_statistics,
    antithetic: false,
    control_variate: false,
    samples: @base.null(),
    max_samples: @base.null(),
    tolerance: @base.null(),
    seed: 0UL,
    steps: @base.null(),
    steps_per_year: @base.null(),
  }
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticAPHestonEngine::with_samples(
  self : MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics],
  samples : Int32,
) -> MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.tolerance), "tolerance already set")
  self.samples = samples
  self
}

///|
pub fn[Rng : @montecarlo.MonteCarloRngPolicy, Generator, Statistics] MakeMCDiscreteArithmeticAPHestonEngine::with_absolute_tolerance(
  self : MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics],
  tolerance : Double,
) -> MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.samples), "number of samples already set")
  @base.ql_require(
    self.policy.allows_error_estimate(),
    "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = tolerance
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticAPHestonEngine::with_max_samples(
  self : MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics],
  samples : Int32,
) -> MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics] {
  self.max_samples = samples
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticAPHestonEngine::with_seed(
  self : MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics],
  seed : UInt64,
) -> MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics] {
  self.seed = seed
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticAPHestonEngine::with_antithetic_variate(
  self : MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics],
  enabled~ : Bool = true,
) -> MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics] {
  self.antithetic = enabled
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticAPHestonEngine::with_steps(
  self : MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics],
  steps : Int32,
) -> MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(
    @base.is_null(self.steps_per_year),
    "number of steps per year already set",
  )
  self.steps = steps
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticAPHestonEngine::with_steps_per_year(
  self : MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics],
  steps : Int32,
) -> MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.steps), "number of steps already set")
  self.steps_per_year = steps
  self
}

///|
pub fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  Statistics,
] MakeMCDiscreteArithmeticAPHestonEngine::build(
  self : MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics],
) -> MCDiscreteArithmeticAPHestonEngine[Statistics] raise @base.QlError {
  MCDiscreteArithmeticAPHestonEngine::with_policy(
    self.process,
    self.antithetic,
    self.samples,
    self.tolerance,
    self.max_samples,
    self.seed,
    time_steps=self.steps,
    time_steps_per_year=self.steps_per_year,
    control_variate=self.control_variate,
    policy=self.policy,
    new_statistics=self.new_statistics,
  )
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticAPHestonEngine::with_control_variate(
  self : MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics],
  enabled~ : Bool = false,
) -> MakeMCDiscreteArithmeticAPHestonEngine[Rng, Generator, Statistics] {
  self.control_variate = enabled
  self
}
