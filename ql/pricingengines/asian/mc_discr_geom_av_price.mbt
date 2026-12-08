// Ported from QuantLib v1.44 ql/pricingengines/asian/mc_discr_geom_av_price.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/asian/mc_discr_geom_av_price.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004 Ferdinando Ametrano

///|
/// Prices a discrete geometric average-price Asian option along one path.
pub struct GeometricAPOPathPricer {
  priv payoff : @instruments.PlainVanillaPayoff
  priv discount : Double
  priv running_product : Double
  priv past_fixings : Int32
}

///|
pub fn GeometricAPOPathPricer::new(
  option_type : @valuation.OptionType,
  strike : Double,
  discount : Double,
  running_product~ : Double = 1.0,
  past_fixings~ : Int32 = 0,
) -> GeometricAPOPathPricer raise @base.QlError {
  @base.ql_require(strike >= 0.0, "negative strike given")
  {
    payoff: @instruments.PlainVanillaPayoff::new(option_type, strike),
    discount,
    running_product,
    past_fixings,
  }
}

///|
pub fn GeometricAPOPathPricer::call(
  self : GeometricAPOPathPricer,
  path : @montecarlo.Path,
) -> Double raise {
  let n = path.length() - 1
  @base.ql_require(n > 0, "the path cannot be empty")
  let mandatory_times = path.time_grid().mandatory_times()
  let includes_initial = mandatory_times.length() > 0 &&
    mandatory_times[0] == 0.0
  let fixings = n + self.past_fixings + (if includes_initial { 1 } else { 0 })
  let exponent = 1.0 / fixings.to_double()
  let mut average_price = 1.0
  let mut product = self.running_product
  if includes_initial {
    product *= path.front()
  }
  for i in 1..<=n {
    let price = path[i]
    if product < @base.QL_MAX_REAL / price {
      product *= price
    } else {
      average_price *= @math.pow(product, exponent)
      product = price
    }
  }
  average_price *= @math.pow(product, exponent)
  self.discount * @valuation.Payoff::evaluate(self.payoff, average_price)
}

///|
/// Monte Carlo engine for a discrete geometric average-price Asian option.
pub struct MCDiscreteGeometricAPEngine[Statistics] {
  priv base : MCDiscreteAveragingAsianEngineBase[@montecarlo.Path, Statistics]
}

///|
pub fn MCDiscreteGeometricAPEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
) -> MCDiscreteGeometricAPEngine[@statistics.Statistics] raise @base.QlError {
  MCDiscreteGeometricAPEngine::with_policy(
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
] MCDiscreteGeometricAPEngine::with_policy(
  process : @equity.GeneralizedBlackScholesProcess,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  policy~ : @montecarlo.SingleVariate[Rng, Generator],
  new_statistics~ : () -> Statistics,
) -> MCDiscreteGeometricAPEngine[Statistics] raise @base.QlError {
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
      let pricer = GeometricAPOPathPricer::new(
        @instruments.TypePayoff::option_type(payoff),
        @instruments.StrikedTypePayoff::strike(payoff),
        discount,
        running_product=asian_accumulator(arguments.running_accumulator),
        past_fixings=asian_past_fixings(arguments.past_fixings),
      )
      fn(path : @montecarlo.Path) raise { pricer.call(path) }
    },
    new_statistics~,
  )
  { base, }
}

///|
pub impl[Statistics] @observe.Observable for MCDiscreteGeometricAPEngine[
  Statistics,
] with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCDiscreteGeometricAPEngine[
  Statistics,
] with fn reset(self) {
  @valuation.AbstractPricingEngine::reset(self.base)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCDiscreteGeometricAPEngine[
  Statistics,
] with fn calculate(self) raise {
  @valuation.AbstractPricingEngine::calculate(self.base)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @options.DiscreteAveragingAsianOptionEngine for MCDiscreteGeometricAPEngine[
  Statistics,
] with fn core(self) {
  @options.DiscreteAveragingAsianOptionEngine::core(self.base)
}

///|
pub fn[Statistics] MCDiscreteGeometricAPEngine::value(
  self : MCDiscreteGeometricAPEngine[Statistics],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
) -> Double raise {
  self.base.value(tolerance, max_samples~)
}

///|
pub fn[Statistics] MCDiscreteGeometricAPEngine::value_with_samples(
  self : MCDiscreteGeometricAPEngine[Statistics],
  samples : Int32,
) -> Double raise {
  self.base.value_with_samples(samples)
}

///|
pub fn[Statistics] MCDiscreteGeometricAPEngine::error_estimate(
  self : MCDiscreteGeometricAPEngine[Statistics],
) -> Double raise {
  self.base.error_estimate()
}

///|
pub fn[Statistics] MCDiscreteGeometricAPEngine::sample_accumulator(
  self : MCDiscreteGeometricAPEngine[Statistics],
) -> Statistics raise {
  self.base.sample_accumulator()
}

///|
pub struct MakeMCDiscreteGeometricAPEngine[Rng, Generator, Statistics] {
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
pub fn MakeMCDiscreteGeometricAPEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> MakeMCDiscreteGeometricAPEngine[
  @randomnumbers.PseudoRandom,
  @montecarlo.PseudoRandomRsgType,
  @statistics.Statistics,
] {
  MakeMCDiscreteGeometricAPEngine::with_policy(
    process,
    @montecarlo.SingleVariate::pseudo_random(),
    @statistics.GenericRiskStatistics::new,
  )
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteGeometricAPEngine::with_policy(
  process : @equity.GeneralizedBlackScholesProcess,
  policy : @montecarlo.SingleVariate[Rng, Generator],
  new_statistics : () -> Statistics,
) -> MakeMCDiscreteGeometricAPEngine[Rng, Generator, Statistics] {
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
pub fn[Rng, Generator, Statistics] MakeMCDiscreteGeometricAPEngine::with_samples(
  self : MakeMCDiscreteGeometricAPEngine[Rng, Generator, Statistics],
  samples : Int32,
) -> MakeMCDiscreteGeometricAPEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.tolerance), "tolerance already set")
  self.samples = samples
  self
}

///|
pub fn[Rng : @montecarlo.MonteCarloRngPolicy, Generator, Statistics] MakeMCDiscreteGeometricAPEngine::with_absolute_tolerance(
  self : MakeMCDiscreteGeometricAPEngine[Rng, Generator, Statistics],
  tolerance : Double,
) -> MakeMCDiscreteGeometricAPEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.samples), "number of samples already set")
  @base.ql_require(
    self.policy.allows_error_estimate(),
    "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = tolerance
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteGeometricAPEngine::with_max_samples(
  self : MakeMCDiscreteGeometricAPEngine[Rng, Generator, Statistics],
  samples : Int32,
) -> MakeMCDiscreteGeometricAPEngine[Rng, Generator, Statistics] {
  self.max_samples = samples
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteGeometricAPEngine::with_seed(
  self : MakeMCDiscreteGeometricAPEngine[Rng, Generator, Statistics],
  seed : UInt64,
) -> MakeMCDiscreteGeometricAPEngine[Rng, Generator, Statistics] {
  self.seed = seed
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteGeometricAPEngine::with_brownian_bridge(
  self : MakeMCDiscreteGeometricAPEngine[Rng, Generator, Statistics],
  enabled~ : Bool = true,
) -> MakeMCDiscreteGeometricAPEngine[Rng, Generator, Statistics] {
  self.brownian_bridge = enabled
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteGeometricAPEngine::with_antithetic_variate(
  self : MakeMCDiscreteGeometricAPEngine[Rng, Generator, Statistics],
  enabled~ : Bool = true,
) -> MakeMCDiscreteGeometricAPEngine[Rng, Generator, Statistics] {
  self.antithetic = enabled
  self
}

///|
pub fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  Statistics,
] MakeMCDiscreteGeometricAPEngine::build(
  self : MakeMCDiscreteGeometricAPEngine[Rng, Generator, Statistics],
) -> MCDiscreteGeometricAPEngine[Statistics] raise @base.QlError {
  MCDiscreteGeometricAPEngine::with_policy(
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
