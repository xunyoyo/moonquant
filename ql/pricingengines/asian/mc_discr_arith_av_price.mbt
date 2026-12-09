// Ported from QuantLib v1.44 ql/pricingengines/asian/mc_discr_arith_av_price.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/asian/mc_discr_arith_av_price.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004 Ferdinando Ametrano

///|
/// Prices a discrete arithmetic average-price Asian option along one path.
pub struct ArithmeticAPOPathPricer {
  priv payoff : @instruments.PlainVanillaPayoff
  priv discount : Double
  priv running_sum : Double
  priv past_fixings : Int32
}

///|
pub fn ArithmeticAPOPathPricer::new(
  option_type : @valuation.OptionType,
  strike : Double,
  discount : Double,
  running_sum~ : Double = 0.0,
  past_fixings~ : Int32 = 0,
) -> ArithmeticAPOPathPricer raise @base.QlError {
  @base.ql_require(strike >= 0.0, "strike less than zero not allowed")
  {
    payoff: @instruments.PlainVanillaPayoff::new(option_type, strike),
    discount,
    running_sum,
    past_fixings,
  }
}

///|
pub fn ArithmeticAPOPathPricer::call(
  self : ArithmeticAPOPathPricer,
  path : @montecarlo.Path,
) -> Double raise {
  let n = path.length()
  @base.ql_require(n > 1, "the path cannot be empty")
  let mandatory_times = path.time_grid().mandatory_times()
  let includes_initial = mandatory_times.length() > 0 &&
    mandatory_times[0] == 0.0
  let (start, fixings) = if includes_initial {
    (0, self.past_fixings + n)
  } else {
    (1, self.past_fixings + n - 1)
  }
  let mut sum = self.running_sum
  for i in start..<n {
    sum += path[i]
  }
  let average_price = sum / fixings.to_double()
  self.discount * @valuation.Payoff::evaluate(self.payoff, average_price)
}

///|
/// Monte Carlo engine for a discrete arithmetic average-price Asian option.
pub struct MCDiscreteArithmeticAPEngine[Statistics] {
  priv base : MCDiscreteAveragingAsianEngineBase[@montecarlo.Path, Statistics]
}

///|
pub fn MCDiscreteArithmeticAPEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  control_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
) -> MCDiscreteArithmeticAPEngine[@statistics.Statistics] raise @base.QlError {
  MCDiscreteArithmeticAPEngine::with_policy(
    process,
    brownian_bridge,
    antithetic_variate,
    control_variate,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    policy=@montecarlo.SingleVariate::pseudo_random(),
    new_statistics=@statistics.GenericRiskStatistics::new,
  )
}

///|
/// Constructs the engine with the caller's RNG policy and sample accumulator.
pub fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  Statistics,
] MCDiscreteArithmeticAPEngine::with_policy(
  process : @equity.GeneralizedBlackScholesProcess,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  control_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  policy~ : @montecarlo.SingleVariate[Rng, Generator],
  new_statistics~ : () -> Statistics,
) -> MCDiscreteArithmeticAPEngine[Statistics] raise @base.QlError {
  let process_1d : &@processes.StochasticProcess1D = process
  let base = MCDiscreteAveragingAsianEngineBase::new(
    process_1d.stochastic_process_1d_as_process(),
    brownian_bridge~,
    antithetic_variate~,
    control_variate~,
    required_samples~,
    required_tolerance~,
    max_samples~,
    seed~,
    allows_error_estimate=policy.allows_error_estimate(),
    make_sequence_generator=(dimension, rng_seed) => {
      policy.make_sequence_generator(dimension, rng_seed)
    },
    make_path_source=(path_process, grid, generator, bridge) => {
      let path_generator = @montecarlo.PathGenerator::with_time_grid(
        path_process, grid, generator, bridge,
      )
      @montecarlo.McPathSource::from_path_generator(path_generator)
    },
    path_pricer=(arguments, _grid) => {
      let payoff = asian_plain_payoff(arguments.payoff)
      let exercise = asian_exercise(arguments.exercise)
      @base.ql_require(
        @valuation.Exercise::type_(exercise) == @valuation.European,
        "wrong exercise given",
      )
      let discount = process
        .risk_free_rate()
        .get()
        .discount(@valuation.Exercise::last_date(exercise))
      let pricer = ArithmeticAPOPathPricer::new(
        @instruments.TypePayoff::option_type(payoff),
        @instruments.StrikedTypePayoff::strike(payoff),
        discount,
        running_sum=asian_accumulator(arguments.running_accumulator),
        past_fixings=asian_past_fixings(arguments.past_fixings),
      )
      fn(path : @montecarlo.Path) raise { pricer.call(path) }
    },
    new_statistics~,
    control_pricing_engine=() => {
      Some(AnalyticDiscreteGeometricAveragePriceAsianEngine::new(process))
    },
    control_path_pricer=(arguments, time_grid) => {
      let payoff = asian_plain_payoff(arguments.payoff)
      let exercise = asian_exercise(arguments.exercise)
      @base.ql_require(
        @valuation.Exercise::type_(exercise) == @valuation.European,
        "wrong exercise given",
      )
      let discount = process
        .risk_free_rate()
        .get()
        .discount_time(time_grid().back())
      let pricer = GeometricAPOPathPricer::new(
        @instruments.TypePayoff::option_type(payoff),
        @instruments.StrikedTypePayoff::strike(payoff),
        discount,
      )
      fn(path : @montecarlo.Path) raise { pricer.call(path) }
    },
  )
  { base, }
}

///|
pub impl[Statistics] @observe.Observable for MCDiscreteArithmeticAPEngine[
  Statistics,
] with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCDiscreteArithmeticAPEngine[
  Statistics,
] with fn reset(self) {
  @valuation.AbstractPricingEngine::reset(self.base)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCDiscreteArithmeticAPEngine[
  Statistics,
] with fn calculate(self) raise {
  @valuation.AbstractPricingEngine::calculate(self.base)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @options.DiscreteAveragingAsianOptionEngine for MCDiscreteArithmeticAPEngine[
  Statistics,
] with fn core(self) {
  @options.DiscreteAveragingAsianOptionEngine::core(self.base)
}

///|
pub fn[Statistics] MCDiscreteArithmeticAPEngine::value(
  self : MCDiscreteArithmeticAPEngine[Statistics],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
) -> Double raise {
  self.base.value(tolerance, max_samples~)
}

///|
pub fn[Statistics] MCDiscreteArithmeticAPEngine::value_with_samples(
  self : MCDiscreteArithmeticAPEngine[Statistics],
  samples : Int32,
) -> Double raise {
  self.base.value_with_samples(samples)
}

///|
pub fn[Statistics] MCDiscreteArithmeticAPEngine::error_estimate(
  self : MCDiscreteArithmeticAPEngine[Statistics],
) -> Double raise {
  self.base.error_estimate()
}

///|
pub fn[Statistics] MCDiscreteArithmeticAPEngine::sample_accumulator(
  self : MCDiscreteArithmeticAPEngine[Statistics],
) -> Statistics raise {
  self.base.sample_accumulator()
}

///|
/// Builder for a discrete arithmetic average-price Asian Monte Carlo engine.
pub struct MakeMCDiscreteArithmeticAPEngine[Rng, Generator, Statistics] {
  priv process : @equity.GeneralizedBlackScholesProcess
  priv mut antithetic : Bool
  priv mut control_variate : Bool
  priv mut samples : Int32
  priv mut max_samples : Int32
  priv mut tolerance : Double
  priv mut brownian_bridge : Bool
  priv mut seed : UInt64
  priv policy : @montecarlo.SingleVariate[Rng, Generator]
  priv new_statistics : () -> Statistics
}

///|
pub fn MakeMCDiscreteArithmeticAPEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> MakeMCDiscreteArithmeticAPEngine[
  @randomnumbers.PseudoRandom,
  @montecarlo.PseudoRandomRsgType,
  @statistics.Statistics,
] {
  MakeMCDiscreteArithmeticAPEngine::with_policy(
    process,
    @montecarlo.SingleVariate::pseudo_random(),
    @statistics.GenericRiskStatistics::new,
  )
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticAPEngine::with_policy(
  process : @equity.GeneralizedBlackScholesProcess,
  policy : @montecarlo.SingleVariate[Rng, Generator],
  new_statistics : () -> Statistics,
) -> MakeMCDiscreteArithmeticAPEngine[Rng, Generator, Statistics] {
  {
    process,
    policy,
    new_statistics,
    antithetic: false,
    control_variate: false,
    samples: @base.null(),
    max_samples: @base.null(),
    tolerance: @base.null(),
    brownian_bridge: true,
    seed: 0UL,
  }
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticAPEngine::with_samples(
  self : MakeMCDiscreteArithmeticAPEngine[Rng, Generator, Statistics],
  samples : Int32,
) -> MakeMCDiscreteArithmeticAPEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.tolerance), "tolerance already set")
  self.samples = samples
  self
}

///|
pub fn[Rng : @montecarlo.MonteCarloRngPolicy, Generator, Statistics] MakeMCDiscreteArithmeticAPEngine::with_absolute_tolerance(
  self : MakeMCDiscreteArithmeticAPEngine[Rng, Generator, Statistics],
  tolerance : Double,
) -> MakeMCDiscreteArithmeticAPEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.samples), "number of samples already set")
  @base.ql_require(
    self.policy.allows_error_estimate(),
    "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = tolerance
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticAPEngine::with_max_samples(
  self : MakeMCDiscreteArithmeticAPEngine[Rng, Generator, Statistics],
  samples : Int32,
) -> MakeMCDiscreteArithmeticAPEngine[Rng, Generator, Statistics] {
  self.max_samples = samples
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticAPEngine::with_seed(
  self : MakeMCDiscreteArithmeticAPEngine[Rng, Generator, Statistics],
  seed : UInt64,
) -> MakeMCDiscreteArithmeticAPEngine[Rng, Generator, Statistics] {
  self.seed = seed
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticAPEngine::with_brownian_bridge(
  self : MakeMCDiscreteArithmeticAPEngine[Rng, Generator, Statistics],
  enabled~ : Bool = true,
) -> MakeMCDiscreteArithmeticAPEngine[Rng, Generator, Statistics] {
  self.brownian_bridge = enabled
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticAPEngine::with_antithetic_variate(
  self : MakeMCDiscreteArithmeticAPEngine[Rng, Generator, Statistics],
  enabled~ : Bool = true,
) -> MakeMCDiscreteArithmeticAPEngine[Rng, Generator, Statistics] {
  self.antithetic = enabled
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticAPEngine::with_control_variate(
  self : MakeMCDiscreteArithmeticAPEngine[Rng, Generator, Statistics],
  enabled~ : Bool = true,
) -> MakeMCDiscreteArithmeticAPEngine[Rng, Generator, Statistics] {
  self.control_variate = enabled
  self
}

///|
pub fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  Statistics,
] MakeMCDiscreteArithmeticAPEngine::build(
  self : MakeMCDiscreteArithmeticAPEngine[Rng, Generator, Statistics],
) -> MCDiscreteArithmeticAPEngine[Statistics] raise @base.QlError {
  MCDiscreteArithmeticAPEngine::with_policy(
    self.process,
    self.brownian_bridge,
    self.antithetic,
    self.control_variate,
    self.samples,
    self.tolerance,
    self.max_samples,
    self.seed,
    policy=self.policy,
    new_statistics=self.new_statistics,
  )
}
