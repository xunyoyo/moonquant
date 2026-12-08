// Ported from QuantLib v1.44 ql/pricingengines/asian/mc_discr_arith_av_strike.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/asian/mc_discr_arith_av_strike.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2007, 2008 StatPro Italia srl
// Copyright (C) 2008 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
/// Prices a discrete arithmetic average-strike Asian option along one path.
pub struct ArithmeticASOPathPricer {
  priv option_type : @valuation.OptionType
  priv discount : Double
  priv running_sum : Double
  priv past_fixings : Int32
  priv fixing_count : Int32
}

///|
pub fn ArithmeticASOPathPricer::new(
  option_type : @valuation.OptionType,
  discount : Double,
  running_sum~ : Double = 0.0,
  past_fixings~ : Int32 = 0,
  fixing_count~ : Int32 = @base.null(),
) -> ArithmeticASOPathPricer {
  { option_type, discount, running_sum, past_fixings, fixing_count, }
}

///|
pub fn ArithmeticASOPathPricer::call(
  self : ArithmeticASOPathPricer,
  path : @montecarlo.Path,
) -> Double raise {
  let n = path.length()
  @base.ql_require(n > 1, "the path cannot be empty")
  let n_fixings = if @base.is_null(self.fixing_count) {
    n
  } else {
    self.fixing_count
  }
  @base.ql_require(
    n_fixings >= 0 && n_fixings <= n,
    "fixingCount (\{n_fixings}) exceeds path length (\{n})",
  )
  let mandatory_times = path.time_grid().mandatory_times()
  let includes_initial = mandatory_times.length() > 0 &&
    mandatory_times[0] == 0.0
  let (start, denominator) = if includes_initial {
    (0, self.past_fixings + n_fixings)
  } else {
    (1, self.past_fixings + n_fixings - 1)
  }
  let mut sum = self.running_sum
  for i in start..<n_fixings {
    sum += path[i]
  }
  let average_strike = sum / denominator.to_double()
  let payoff = @instruments.PlainVanillaPayoff::new(
    self.option_type,
    average_strike,
  )
  self.discount * @valuation.Payoff::evaluate(payoff, path.back())
}

///|
/// Monte Carlo engine for a discrete arithmetic average-strike Asian option.
pub struct MCDiscreteArithmeticASEngine[Statistics] {
  priv base : MCDiscreteAveragingAsianEngineBase[@montecarlo.Path, Statistics]
}

///|
pub fn MCDiscreteArithmeticASEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
) -> MCDiscreteArithmeticASEngine[@statistics.Statistics] raise @base.QlError {
  MCDiscreteArithmeticASEngine::with_policy(
    process,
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
/// Constructs the engine with the caller's RNG policy and sample accumulator.
pub fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  Statistics,
] MCDiscreteArithmeticASEngine::with_policy(
  process : @equity.GeneralizedBlackScholesProcess,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  policy~ : @montecarlo.SingleVariate[Rng, Generator],
  new_statistics~ : () -> Statistics,
) -> MCDiscreteArithmeticASEngine[Statistics] raise @base.QlError {
  let process_1d : &@processes.StochasticProcess1D = process
  let base = MCDiscreteAveragingAsianEngineBase::new(
    process_1d.stochastic_process_1d_as_process(),
    brownian_bridge~,
    antithetic_variate~,
    control_variate=false,
    required_samples~,
    required_tolerance~,
    max_samples~,
    seed~,
    include_exercise_date=true,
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
    path_pricer=(arguments, grid) => {
      let payoff = asian_plain_payoff(arguments.payoff)
      let exercise = asian_exercise(arguments.exercise)
      @base.ql_require(
        @valuation.Exercise::type_(exercise) == @valuation.European,
        "wrong exercise given",
      )
      let exercise_date = @valuation.Exercise::last_date(exercise)
      let last_fixing = arguments.fixing_dates[arguments.fixing_dates.length() -
        1]
      let last_fixing_time = @processes.StochasticProcess1D::time(
        process, last_fixing,
      )
      let exercise_time = @processes.StochasticProcess1D::time(
        process, exercise_date,
      )
      let fixing_count = if exercise_time > last_fixing_time {
        grid.size() - 1
      } else {
        @base.null()
      }
      let discount = process.risk_free_rate().get().discount(exercise_date)
      let pricer = ArithmeticASOPathPricer::new(
        @instruments.TypePayoff::option_type(payoff),
        discount,
        running_sum=asian_accumulator(arguments.running_accumulator),
        past_fixings=asian_past_fixings(arguments.past_fixings),
        fixing_count~,
      )
      fn(path : @montecarlo.Path) raise { pricer.call(path) }
    },
    new_statistics~,
  )
  { base, }
}

///|
pub impl[Statistics] @observe.Observable for MCDiscreteArithmeticASEngine[
  Statistics,
] with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCDiscreteArithmeticASEngine[
  Statistics,
] with fn reset(self) {
  @valuation.AbstractPricingEngine::reset(self.base)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCDiscreteArithmeticASEngine[
  Statistics,
] with fn calculate(self) raise {
  @valuation.AbstractPricingEngine::calculate(self.base)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @options.DiscreteAveragingAsianOptionEngine for MCDiscreteArithmeticASEngine[
  Statistics,
] with fn core(self) {
  @options.DiscreteAveragingAsianOptionEngine::core(self.base)
}

///|
pub fn[Statistics] MCDiscreteArithmeticASEngine::value(
  self : MCDiscreteArithmeticASEngine[Statistics],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
) -> Double raise {
  self.base.value(tolerance, max_samples~)
}

///|
pub fn[Statistics] MCDiscreteArithmeticASEngine::value_with_samples(
  self : MCDiscreteArithmeticASEngine[Statistics],
  samples : Int32,
) -> Double raise {
  self.base.value_with_samples(samples)
}

///|
pub fn[Statistics] MCDiscreteArithmeticASEngine::error_estimate(
  self : MCDiscreteArithmeticASEngine[Statistics],
) -> Double raise {
  self.base.error_estimate()
}

///|
pub fn[Statistics] MCDiscreteArithmeticASEngine::sample_accumulator(
  self : MCDiscreteArithmeticASEngine[Statistics],
) -> Statistics raise {
  self.base.sample_accumulator()
}

///|
/// Builder for a discrete arithmetic average-strike Asian Monte Carlo engine.
pub struct MakeMCDiscreteArithmeticASEngine[Rng, Generator, Statistics] {
  priv process : @equity.GeneralizedBlackScholesProcess
  priv mut antithetic : Bool
  priv mut samples : Int32
  priv mut max_samples : Int32
  priv mut tolerance : Double
  priv mut brownian_bridge : Bool
  priv mut seed : UInt64
  priv policy : @montecarlo.SingleVariate[Rng, Generator]
  priv new_statistics : () -> Statistics
}

///|
pub fn MakeMCDiscreteArithmeticASEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> MakeMCDiscreteArithmeticASEngine[
  @randomnumbers.PseudoRandom,
  @montecarlo.PseudoRandomRsgType,
  @statistics.Statistics,
] {
  MakeMCDiscreteArithmeticASEngine::with_policy(
    process,
    @montecarlo.SingleVariate::pseudo_random(),
    @statistics.GenericRiskStatistics::new,
  )
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticASEngine::with_policy(
  process : @equity.GeneralizedBlackScholesProcess,
  policy : @montecarlo.SingleVariate[Rng, Generator],
  new_statistics : () -> Statistics,
) -> MakeMCDiscreteArithmeticASEngine[Rng, Generator, Statistics] {
  {
    process,
    policy,
    new_statistics,
    antithetic: false,
    samples: @base.null(),
    max_samples: @base.null(),
    tolerance: @base.null(),
    brownian_bridge: true,
    seed: 0UL,
  }
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticASEngine::with_samples(
  self : MakeMCDiscreteArithmeticASEngine[Rng, Generator, Statistics],
  samples : Int32,
) -> MakeMCDiscreteArithmeticASEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.tolerance), "tolerance already set")
  self.samples = samples
  self
}

///|
pub fn[Rng : @montecarlo.MonteCarloRngPolicy, Generator, Statistics] MakeMCDiscreteArithmeticASEngine::with_absolute_tolerance(
  self : MakeMCDiscreteArithmeticASEngine[Rng, Generator, Statistics],
  tolerance : Double,
) -> MakeMCDiscreteArithmeticASEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.samples), "number of samples already set")
  @base.ql_require(
    self.policy.allows_error_estimate(),
    "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = tolerance
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticASEngine::with_max_samples(
  self : MakeMCDiscreteArithmeticASEngine[Rng, Generator, Statistics],
  samples : Int32,
) -> MakeMCDiscreteArithmeticASEngine[Rng, Generator, Statistics] {
  self.max_samples = samples
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticASEngine::with_seed(
  self : MakeMCDiscreteArithmeticASEngine[Rng, Generator, Statistics],
  seed : UInt64,
) -> MakeMCDiscreteArithmeticASEngine[Rng, Generator, Statistics] {
  self.seed = seed
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticASEngine::with_brownian_bridge(
  self : MakeMCDiscreteArithmeticASEngine[Rng, Generator, Statistics],
  enabled~ : Bool = true,
) -> MakeMCDiscreteArithmeticASEngine[Rng, Generator, Statistics] {
  self.brownian_bridge = enabled
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteArithmeticASEngine::with_antithetic_variate(
  self : MakeMCDiscreteArithmeticASEngine[Rng, Generator, Statistics],
  enabled~ : Bool = true,
) -> MakeMCDiscreteArithmeticASEngine[Rng, Generator, Statistics] {
  self.antithetic = enabled
  self
}

///|
pub fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  Statistics,
] MakeMCDiscreteArithmeticASEngine::build(
  self : MakeMCDiscreteArithmeticASEngine[Rng, Generator, Statistics],
) -> MCDiscreteArithmeticASEngine[Statistics] raise @base.QlError {
  MCDiscreteArithmeticASEngine::with_policy(
    self.process,
    self.brownian_bridge,
    self.antithetic,
    self.samples,
    self.tolerance,
    self.max_samples,
    self.seed,
    policy=self.policy,
    new_statistics=self.new_statistics,
  )
}
