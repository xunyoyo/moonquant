// Ported from QuantLib v1.44 ql/pricingengines/asian/mc_discr_geom_av_price_heston.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/asian/mc_discr_geom_av_price_heston.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Jack Gillett

///|
/// Prices a discrete geometric average-price Asian option on a Heston path.
pub struct GeometricAPOHestonPathPricer {
  priv payoff : @instruments.PlainVanillaPayoff
  priv discount : Double
  priv fixing_indices : Array[Int32]
  priv running_product : Double
  priv past_fixings : Int32
}

///|
pub fn GeometricAPOHestonPathPricer::new(
  option_type : @valuation.OptionType,
  strike : Double,
  discount : Double,
  fixing_indices : Array[Int32],
  running_product~ : Double = 1.0,
  past_fixings~ : Int32 = 0,
) -> GeometricAPOHestonPathPricer raise @base.QlError {
  @base.ql_require(strike >= 0.0, "strike less than zero not allowed")
  {
    payoff: @instruments.PlainVanillaPayoff::new(option_type, strike),
    discount,
    fixing_indices: fixing_indices.copy(),
    running_product,
    past_fixings,
  }
}

///|
pub fn GeometricAPOHestonPathPricer::call(
  self : GeometricAPOHestonPathPricer,
  multi_path : @montecarlo.MultiPath,
) -> Double raise {
  let path = multi_path.at(0)
  @base.ql_require(path.length() > 0, "the path cannot be empty")
  let fixings = self.past_fixings + self.fixing_indices.length()
  let exponent = 1.0 / fixings.to_double()
  let mut average_price = 1.0
  let mut product = self.running_product
  for index in self.fixing_indices {
    let price = path.at(index)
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
/// Heston Monte Carlo engine for a discrete geometric average-price Asian.
pub struct MCDiscreteGeometricAPHestonEngine[Statistics] {
  priv base : MCDiscreteAveragingAsianEngineBase[
    @montecarlo.MultiPath,
    Statistics,
  ]
}

///|
pub fn MCDiscreteGeometricAPHestonEngine::new(
  process : @heston_hybrid.HestonProcess,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  time_steps~ : Int32 = @base.null(),
  time_steps_per_year~ : Int32 = @base.null(),
) -> MCDiscreteGeometricAPHestonEngine[@statistics.Statistics] raise @base.QlError {
  MCDiscreteGeometricAPHestonEngine::with_policy(
    process,
    antithetic_variate,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    time_steps~,
    time_steps_per_year~,
    risk_free_rate=() => process.risk_free_rate(),
    policy=@montecarlo.MultiVariate::pseudo_random(),
    new_statistics=@statistics.GenericRiskStatistics::new,
  )
}

///|
/// Constructs the engine with the caller's RNG policy and sample accumulator.
pub fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  Statistics,
] MCDiscreteGeometricAPHestonEngine::with_policy(
  process : &@processes.StochasticProcess,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  time_steps~ : Int32 = @base.null(),
  time_steps_per_year~ : Int32 = @base.null(),
  risk_free_rate~ : () -> @observe.Handle[&@yield.YieldTermStructure],
  policy~ : @montecarlo.MultiVariate[Rng, Generator],
  new_statistics~ : () -> Statistics,
) -> MCDiscreteGeometricAPHestonEngine[Statistics] raise @base.QlError {
  @base.ql_require(
    @base.is_null(time_steps) || @base.is_null(time_steps_per_year),
    "both time steps and time steps per year were provided",
  )
  let base = MCDiscreteAveragingAsianEngineBase::new(
    process,
    brownian_bridge=false,
    antithetic_variate~,
    control_variate=false,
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
    make_path_source=(path_process, grid, generator, bridge) => {
      let path_generator = @montecarlo.MultiPathGenerator::new(
        path_process,
        grid,
        generator,
        brownian_bridge=bridge,
      )
      @montecarlo.McPathSource::from_multi_path_generator(path_generator)
    },
    path_pricer=(arguments, grid) => {
      let payoff = asian_plain_payoff(arguments.payoff)
      let exercise = asian_exercise(arguments.exercise)
      @base.ql_require(
        @valuation.Exercise::type_(exercise) == @valuation.European,
        "wrong exercise given",
      )
      let fixing_times = grid.mandatory_times()
      let fixing_indices = fixing_times.map(time => grid.closest_index(time))
      let discount = risk_free_rate()
        .get()
        .discount(@valuation.Exercise::last_date(exercise))
      let pricer = GeometricAPOHestonPathPricer::new(
        @instruments.TypePayoff::option_type(payoff),
        @instruments.StrikedTypePayoff::strike(payoff),
        discount,
        fixing_indices,
        running_product=asian_accumulator(arguments.running_accumulator),
        past_fixings=asian_past_fixings(arguments.past_fixings),
      )
      fn(path : @montecarlo.MultiPath) raise { pricer.call(path) }
    },
    new_statistics~,
  )
  { base, }
}

///|
pub impl[Statistics] @observe.Observable for MCDiscreteGeometricAPHestonEngine[
  Statistics,
] with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCDiscreteGeometricAPHestonEngine[
  Statistics,
] with fn reset(self) {
  @valuation.AbstractPricingEngine::reset(self.base)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCDiscreteGeometricAPHestonEngine[
  Statistics,
] with fn calculate(self) raise {
  @valuation.AbstractPricingEngine::calculate(self.base)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @options.DiscreteAveragingAsianOptionEngine for MCDiscreteGeometricAPHestonEngine[
  Statistics,
] with fn core(self) {
  @options.DiscreteAveragingAsianOptionEngine::core(self.base)
}

///|
pub fn[Statistics] MCDiscreteGeometricAPHestonEngine::value(
  self : MCDiscreteGeometricAPHestonEngine[Statistics],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
) -> Double raise {
  self.base.value(tolerance, max_samples~)
}

///|
pub fn[Statistics] MCDiscreteGeometricAPHestonEngine::value_with_samples(
  self : MCDiscreteGeometricAPHestonEngine[Statistics],
  samples : Int32,
) -> Double raise {
  self.base.value_with_samples(samples)
}

///|
pub fn[Statistics] MCDiscreteGeometricAPHestonEngine::error_estimate(
  self : MCDiscreteGeometricAPHestonEngine[Statistics],
) -> Double raise {
  self.base.error_estimate()
}

///|
pub fn[Statistics] MCDiscreteGeometricAPHestonEngine::sample_accumulator(
  self : MCDiscreteGeometricAPHestonEngine[Statistics],
) -> Statistics raise {
  self.base.sample_accumulator()
}

///|
pub struct MakeMCDiscreteGeometricAPHestonEngine[Rng, Generator, Statistics] {
  priv process : &@processes.StochasticProcess
  priv mut antithetic : Bool
  priv mut samples : Int32
  priv mut max_samples : Int32
  priv mut tolerance : Double
  priv mut seed : UInt64
  priv mut steps : Int32
  priv mut steps_per_year : Int32
  priv policy : @montecarlo.MultiVariate[Rng, Generator]
  priv new_statistics : () -> Statistics
  priv risk_free_rate : () -> @observe.Handle[&@yield.YieldTermStructure]
}

///|
pub fn MakeMCDiscreteGeometricAPHestonEngine::new(
  process : @heston_hybrid.HestonProcess,
) -> MakeMCDiscreteGeometricAPHestonEngine[
  @randomnumbers.PseudoRandom,
  @montecarlo.PseudoRandomRsgType,
  @statistics.Statistics,
] {
  MakeMCDiscreteGeometricAPHestonEngine::with_policy(
    process,
    risk_free_rate=() => process.risk_free_rate(),
    @montecarlo.MultiVariate::pseudo_random(),
    @statistics.GenericRiskStatistics::new,
  )
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteGeometricAPHestonEngine::with_policy(
  process : &@processes.StochasticProcess,
  risk_free_rate~ : () -> @observe.Handle[&@yield.YieldTermStructure],
  policy : @montecarlo.MultiVariate[Rng, Generator],
  new_statistics : () -> Statistics,
) -> MakeMCDiscreteGeometricAPHestonEngine[Rng, Generator, Statistics] {
  {
    process,
    policy,
    new_statistics,
    risk_free_rate,
    antithetic: false,
    samples: @base.null(),
    max_samples: @base.null(),
    tolerance: @base.null(),
    seed: 0UL,
    steps: @base.null(),
    steps_per_year: @base.null(),
  }
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteGeometricAPHestonEngine::with_samples(
  self : MakeMCDiscreteGeometricAPHestonEngine[Rng, Generator, Statistics],
  samples : Int32,
) -> MakeMCDiscreteGeometricAPHestonEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.tolerance), "tolerance already set")
  self.samples = samples
  self
}

///|
pub fn[Rng : @montecarlo.MonteCarloRngPolicy, Generator, Statistics] MakeMCDiscreteGeometricAPHestonEngine::with_absolute_tolerance(
  self : MakeMCDiscreteGeometricAPHestonEngine[Rng, Generator, Statistics],
  tolerance : Double,
) -> MakeMCDiscreteGeometricAPHestonEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.samples), "number of samples already set")
  @base.ql_require(
    self.policy.allows_error_estimate(),
    "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = tolerance
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteGeometricAPHestonEngine::with_max_samples(
  self : MakeMCDiscreteGeometricAPHestonEngine[Rng, Generator, Statistics],
  samples : Int32,
) -> MakeMCDiscreteGeometricAPHestonEngine[Rng, Generator, Statistics] {
  self.max_samples = samples
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteGeometricAPHestonEngine::with_seed(
  self : MakeMCDiscreteGeometricAPHestonEngine[Rng, Generator, Statistics],
  seed : UInt64,
) -> MakeMCDiscreteGeometricAPHestonEngine[Rng, Generator, Statistics] {
  self.seed = seed
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteGeometricAPHestonEngine::with_antithetic_variate(
  self : MakeMCDiscreteGeometricAPHestonEngine[Rng, Generator, Statistics],
  enabled~ : Bool = true,
) -> MakeMCDiscreteGeometricAPHestonEngine[Rng, Generator, Statistics] {
  self.antithetic = enabled
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteGeometricAPHestonEngine::with_steps(
  self : MakeMCDiscreteGeometricAPHestonEngine[Rng, Generator, Statistics],
  steps : Int32,
) -> MakeMCDiscreteGeometricAPHestonEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(
    @base.is_null(self.steps_per_year),
    "number of steps per year already set",
  )
  self.steps = steps
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCDiscreteGeometricAPHestonEngine::with_steps_per_year(
  self : MakeMCDiscreteGeometricAPHestonEngine[Rng, Generator, Statistics],
  steps : Int32,
) -> MakeMCDiscreteGeometricAPHestonEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.steps), "number of steps already set")
  self.steps_per_year = steps
  self
}

///|
pub fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  Statistics,
] MakeMCDiscreteGeometricAPHestonEngine::build(
  self : MakeMCDiscreteGeometricAPHestonEngine[Rng, Generator, Statistics],
) -> MCDiscreteGeometricAPHestonEngine[Statistics] raise @base.QlError {
  MCDiscreteGeometricAPHestonEngine::with_policy(
    self.process,
    self.antithetic,
    self.samples,
    self.tolerance,
    self.max_samples,
    self.seed,
    time_steps=self.steps,
    time_steps_per_year=self.steps_per_year,
    risk_free_rate=self.risk_free_rate,
    policy=self.policy,
    new_statistics=self.new_statistics,
  )
}
