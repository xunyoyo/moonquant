// Ported from QuantLib v1.44 ql/pricingengines/basket/mcamericanbasketengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/basket/mcamericanbasketengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 Neil Firth
// Copyright (C) 2006 Klaus Spanderen
// Copyright (C) 2007, 2008 StatPro Italia srl

///|
pub struct AmericanBasketPathPricer {
  priv asset_number : Int32
  priv payoff : &@options.BasketPayoff
  priv scaling_value : Double
  priv basis : Array[(@linear_algebra.QlArray) -> Double raise]
}

///|
pub fn AmericanBasketPathPricer::new(
  asset_number : Int32,
  payoff : &@valuation.Payoff,
  polynomial_order~ : Int32 = 2,
  polynomial_type~ : @montecarlo.PolynomialType = Monomial,
) -> Self raise @base.QlError {
  let basis = @montecarlo.LsmBasisSystem::multi_path_basis_system(
    asset_number, polynomial_order, polynomial_type,
  )
  match polynomial_type {
    Monomial | Laguerre | Hermite | Hyperbolic | Chebyshev2nd => ()
    Legendre | Chebyshev => @base.ql_fail("insufficient polynomial type")
  }
  // dynamic_pointer_cast<BasketPayoff> in mcamericanbasketengine.cpp:41-43 (D0253, K0056).
  let basket = @options.as_basket_payoff(payoff)
  @base.ql_require(basket is Some(_), "payoff not a basket payoff")
  let payoff = basket.unwrap()
  let underlying_payoff = @options.BasketPayoff::base_payoff(payoff)
  let scaling_value = match
    @instruments.as_striked_type_payoff(underlying_payoff) {
    Some(striked) => 1.0 / @instruments.StrikedTypePayoff::strike(striked)
    None => 1.0
  }
  basis.push(state => {
    american_basket_exercise_value(payoff, scaling_value, state)
  })
  { asset_number, payoff, scaling_value, basis, }
}

///|
pub fn AmericanBasketPathPricer::state(
  self : Self,
  path : @montecarlo.MultiPath,
  t : Int32,
) -> @linear_algebra.QlArray raise @base.QlError {
  @base.ql_require(
    path.asset_number() == self.asset_number,
    "invalid multipath",
  )
  let state = @linear_algebra.QlArray::new(self.asset_number)
  for i in 0..<self.asset_number {
    state[i] = path[i].at(t) * self.scaling_value
  }
  state
}

///|
fn american_basket_exercise_value(
  payoff : &@options.BasketPayoff,
  scaling_value : Double,
  state : @linear_algebra.QlArray,
) -> Double raise {
  let value = @options.BasketPayoff::accumulate(payoff, state)
  @valuation.Payoff::evaluate(payoff, value / scaling_value)
}

///|
pub fn AmericanBasketPathPricer::call(
  self : Self,
  path : @montecarlo.MultiPath,
  t : Int32,
) -> Double raise {
  american_basket_exercise_value(
    self.payoff,
    self.scaling_value,
    self.state(path, t),
  )
}

///|
/// Returns a copy of the regression basis, including the exercise value (K0033).
pub fn AmericanBasketPathPricer::basis_system(
  self : Self,
) -> Array[(@linear_algebra.QlArray) -> Double raise] {
  self.basis.copy()
}

///|
pub struct MCAmericanBasketEngine {
  priv state : @framework.MCLongstaffSchwartzEngineBase[
    @montecarlo.MultiPath,
    @linear_algebra.QlArray,
    @options.BasketOptionArguments,
    @instruments.MultiAssetOptionResults,
    @statistics.Statistics,
  ]
}

///|
pub fn MCAmericanBasketEngine::new(
  process : @multi.StochasticProcessArray,
  time_steps : Int32,
  time_steps_per_year : Int32,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  calibration_samples~ : Int32 = @base.QL_MAX_INTEGER,
  polynomial_order~ : Int32 = 2,
  polynomial_type~ : @montecarlo.PolynomialType = Monomial,
) -> Self raise @base.QlError {
  MCAmericanBasketEngine::with_rng(
    process,
    time_steps,
    time_steps_per_year,
    brownian_bridge,
    antithetic_variate,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    @montecarlo.MultiVariate::pseudo_random(),
    calibration_samples~,
    polynomial_order~,
    polynomial_type~,
  )
}

///|
pub fn[
  R : @montecarlo.MonteCarloRngPolicy,
  G : @montecarlo.MonteCarloSequenceGenerator,
] MCAmericanBasketEngine::with_rng(
  process : @multi.StochasticProcessArray,
  time_steps : Int32,
  time_steps_per_year : Int32,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  rng : @montecarlo.MultiVariate[R, G],
  calibration_samples~ : Int32 = @base.QL_MAX_INTEGER,
  polynomial_order~ : Int32 = 2,
  polynomial_type~ : @montecarlo.PolynomialType = Monomial,
) -> Self raise @base.QlError {
  let core = basket_engine_core()
  let state = @framework.MCLongstaffSchwartzEngineBase::new(
    core,
    process,
    Some(time_steps),
    Some(time_steps_per_year),
    brownian_bridge,
    antithetic_variate,
    false,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    required_calibration_samples=calibration_samples,
    get_exercise=args => basket_exercise(args),
    lsm_path_pricer=grid => {
      @base.ql_require(process.size() > 0, "Stochastic process array required")
      let asset = match
        @equity.as_generalized_black_scholes_process(process.process(0)) {
        Some(asset) => asset
        None => @base.ql_fail("generalized Black-Scholes process required")
      }
      let args = core.get_arguments()
      let exercise = basket_exercise(args)
      // Mirrors the cast in mcamericanbasketengine.hpp:171 (D0246, K0053).
      let early_exercise = exercise.as_early_exercise()
      @base.ql_require(early_exercise is Some(_), "wrong exercise given")
      @base.ql_require(
        !early_exercise.unwrap().payoff_at_expiry(),
        "payoff at expiry not handled",
      )
      let payoff = match args.payoff {
        Some(payoff) => payoff
        None => @base.ql_fail("payoff not a basket payoff")
      }
      let pricer = AmericanBasketPathPricer::new(
        process.size(),
        payoff,
        polynomial_order~,
        polynomial_type~,
      )
      let exercise_pricer = @montecarlo.EarlyExercisePathPricer::new(
        call=(path, t) => pricer.call(path, t),
        state=(path, t) => pricer.state(path, t),
        basis_system=() => pricer.basis_system(),
      )
      @montecarlo.LongstaffSchwartzPathPricer::new(
        grid,
        exercise_pricer,
        asset.risk_free_rate().get(),
      )
    },
    make_calibration_source=(process, grid, dimension, seed, bridge) => {
      basket_path_source(rng, process, grid, dimension, seed, bridge)
    },
    make_pricing_source=(process, grid, dimension, seed, bridge) => {
      basket_path_source(rng, process, grid, dimension, seed, bridge)
    },
    new_statistics=@statistics.GenericRiskStatistics::new,
    samples=statistics => {
      @statistics.ConvergenceStatisticsBase::samples(statistics)
    },
    mean=statistics => @statistics.ConvergenceStatisticsBase::mean(statistics),
    error_estimate=statistics => {
      @statistics.ConvergenceStatisticsBase::error_estimate(statistics)
    },
    accumulate=(statistics, value, weight) => {
      @statistics.ConvergenceStatisticsBase::add_sample(
        statistics, value, weight,
      )
    },
    allows_error_estimate=rng.allows_error_estimate(),
  )
  { state, }
}

///|
pub impl @observe.Observable for MCAmericanBasketEngine with fn node(self) {
  @observe.Observable::node(self.state)
}

///|
pub impl @valuation.AbstractPricingEngine for MCAmericanBasketEngine with fn reset(
  self,
) {
  self.state.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for MCAmericanBasketEngine with fn calculate(
  self,
) raise {
  self.state.calculate()
}

///|
pub impl @options.BasketOptionEngine for MCAmericanBasketEngine with fn core(
  self,
) {
  self.state.core
}

///|
fn MCAmericanBasketEngine::active_simulation(
  self : Self,
) -> BasketMcSimulation[@statistics.Statistics] raise @base.QlError {
  match self.state.simulation {
    Some(simulation) => simulation
    None => @base.ql_fail("simulation has not been run yet")
  }
}

///|
pub fn MCAmericanBasketEngine::calculate_mc(
  self : Self,
  required_tolerance : Double,
  required_samples : Int32,
  max_samples : Int32,
) -> Unit raise {
  self
  .active_simulation()
  .calculate(required_tolerance, required_samples, max_samples)
}

///|
pub fn MCAmericanBasketEngine::value(
  self : Self,
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
  min_samples~ : Int32 = 1023,
) -> Double raise {
  self.active_simulation().value(tolerance, max_samples~, min_samples~)
}

///|
pub fn MCAmericanBasketEngine::value_with_samples(
  self : Self,
  samples : Int32,
) -> Double raise {
  self.active_simulation().valueWithSamples(samples)
}

///|
pub fn MCAmericanBasketEngine::error_estimate(self : Self) -> Double raise {
  self.active_simulation().errorEstimate()
}

///|
/// Returns an independent copy of the pricing samples (K0033).
pub fn MCAmericanBasketEngine::sample_accumulator(
  self : Self,
) -> @statistics.Statistics raise {
  copy_basket_statistics(self.active_simulation().sampleAccumulator())
}

///|
pub struct MakeMCAmericanBasketEngine[R, G] {
  priv process : @multi.StochasticProcessArray
  priv config : BasketMcConfig
  priv rng : @montecarlo.MultiVariate[R, G]
  priv mut calibration_samples : Int32
  priv mut polynomial_order : Int32
  priv mut polynomial_type : @montecarlo.PolynomialType
}

///|
pub fn MakeMCAmericanBasketEngine::new(
  process : @multi.StochasticProcessArray,
) -> Self[@randomnumbers.PseudoRandom, @montecarlo.PseudoRandomRsgType] {
  MakeMCAmericanBasketEngine::with_rng(
    process,
    @montecarlo.MultiVariate::pseudo_random(),
  )
}

///|
pub fn[R, G] MakeMCAmericanBasketEngine::with_rng(
  process : @multi.StochasticProcessArray,
  rng : @montecarlo.MultiVariate[R, G],
) -> Self[R, G] {
  {
    process,
    config: BasketMcConfig::new(),
    rng,
    calibration_samples: @base.null(),
    polynomial_order: 2,
    polynomial_type: Monomial,
  }
}

///|
pub fn[R, G] MakeMCAmericanBasketEngine::withSteps(
  self : Self[R, G],
  steps : Int32,
) -> Self[R, G] {
  self.config.steps = steps
  self
}

///|
pub fn[R, G] MakeMCAmericanBasketEngine::withStepsPerYear(
  self : Self[R, G],
  steps : Int32,
) -> Self[R, G] {
  self.config.steps_per_year = steps
  self
}

///|
pub fn[R, G] MakeMCAmericanBasketEngine::withBrownianBridge(
  self : Self[R, G],
  enabled~ : Bool = true,
) -> Self[R, G] {
  self.config.brownian_bridge = enabled
  self
}

///|
pub fn[R, G] MakeMCAmericanBasketEngine::withAntitheticVariate(
  self : Self[R, G],
  enabled~ : Bool = true,
) -> Self[R, G] {
  self.config.antithetic = enabled
  self
}

///|
pub fn[R, G] MakeMCAmericanBasketEngine::withSamples(
  self : Self[R, G],
  samples : Int32,
) -> Self[R, G] raise @base.QlError {
  self.config.set_samples(samples)
  self
}

///|
pub fn[R : @montecarlo.MonteCarloRngPolicy, G] MakeMCAmericanBasketEngine::withAbsoluteTolerance(
  self : Self[R, G],
  tolerance : Double,
) -> Self[R, G] raise @base.QlError {
  self.config.set_tolerance(tolerance, self.rng.allows_error_estimate())
  self
}

///|
pub fn[R, G] MakeMCAmericanBasketEngine::withMaxSamples(
  self : Self[R, G],
  samples : Int32,
) -> Self[R, G] {
  self.config.max_samples = samples
  self
}

///|
pub fn[R, G] MakeMCAmericanBasketEngine::withSeed(
  self : Self[R, G],
  seed : UInt64,
) -> Self[R, G] {
  self.config.seed = seed
  self
}

///|
pub fn[R, G] MakeMCAmericanBasketEngine::withCalibrationSamples(
  self : Self[R, G],
  samples : Int32,
) -> Self[R, G] {
  self.calibration_samples = samples
  self
}

///|
pub fn[R, G] MakeMCAmericanBasketEngine::withPolynomialOrder(
  self : Self[R, G],
  order : Int32,
) -> Self[R, G] {
  self.polynomial_order = order
  self
}

///|
pub fn[R, G] MakeMCAmericanBasketEngine::withBasisSystem(
  self : Self[R, G],
  polynomial_type : @montecarlo.PolynomialType,
) -> Self[R, G] {
  self.polynomial_type = polynomial_type
  self
}

///|
/// Builds the engine (the C++ conversion operator).
pub fn[
  R : @montecarlo.MonteCarloRngPolicy,
  G : @montecarlo.MonteCarloSequenceGenerator,
] MakeMCAmericanBasketEngine::build(
  self : Self[R, G],
) -> MCAmericanBasketEngine raise @base.QlError {
  let config = self.config
  config.check_factory_steps()
  MCAmericanBasketEngine::with_rng(
    self.process,
    config.steps,
    config.steps_per_year,
    config.brownian_bridge,
    config.antithetic,
    config.samples,
    config.tolerance,
    config.max_samples,
    config.seed,
    self.rng,
    calibration_samples=self.calibration_samples,
    polynomial_order=self.polynomial_order,
    polynomial_type=self.polynomial_type,
  )
}
