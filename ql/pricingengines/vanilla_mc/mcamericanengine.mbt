// Ported from QuantLib v1.44 ql/pricingengines/vanilla/mcamericanengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/mcamericanengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Klaus Spanderen
// Copyright (C) 2007 StatPro Italia srl
// Copyright (C) 2016 Peter Caspers
// Copyright (C) 2022 Jonghee Lee

///|
/// American option path pricer used by the Longstaff-Schwartz regression.
pub struct AmericanPathPricer {
  priv payoff : &@valuation.Payoff
  priv scaling_value : Double
  priv basis : Array[(Double) -> Double raise]
}

///|
/// Builds a pricer and appends its exercise payoff to the regression basis.
pub fn AmericanPathPricer::new(
  payoff : &@valuation.Payoff,
  polynomial_order : Int32,
  polynomial_type : @montecarlo.PolynomialType,
) -> Self raise @base.QlError {
  let basis = @montecarlo.LsmBasisSystem::path_basis_system(
    polynomial_order, polynomial_type,
  )
  match polynomial_type {
    Monomial | Laguerre | Hermite | Hyperbolic | Chebyshev2nd => ()
    Legendre | Chebyshev => @base.ql_fail("insufficient polynomial type")
  }
  let scaling_value = match @instruments.as_striked_type_payoff(payoff) {
    Some(striked) => 1.0 / @instruments.StrikedTypePayoff::strike(striked)
    None => 1.0
  }
  basis.push(state => american_path_exercise_value(payoff, scaling_value, state))
  { payoff, scaling_value, basis, }
}

///|
fn american_path_exercise_value(
  payoff : &@valuation.Payoff,
  scaling_value : Double,
  state : Double,
) -> Double raise {
  @valuation.Payoff::evaluate(payoff, state / scaling_value)
}

///|
/// Returns the scaled underlying value at path time `t`.
pub fn AmericanPathPricer::state(
  self : Self,
  path : @montecarlo.Path,
  t : Int32,
) -> Double {
  path.get(t) * self.scaling_value
}

///|
/// Returns the early-exercise value at path time `t`.
pub fn AmericanPathPricer::operator(
  self : Self,
  path : @montecarlo.Path,
  t : Int32,
) -> Double raise {
  american_path_exercise_value(
    self.payoff,
    self.scaling_value,
    self.state(path, t),
  )
}

///|
/// Returns a copy of the regression basis, including the payoff term (K0033).
pub fn AmericanPathPricer::basis_system(
  self : Self,
) -> Array[(Double) -> Double raise] {
  self.basis.copy()
}

///|
/// Prices American vanilla options using Longstaff-Schwartz Monte Carlo.
pub struct MCAmericanEngine {
  priv state : @framework.MCLongstaffSchwartzEngineBase[
    @montecarlo.Path,
    Double,
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
    @statistics.GeneralStatistics,
  ]
  priv core : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv control_enabled : Bool
}

///|
fn[R, G : @montecarlo.MonteCarloSequenceGenerator] american_path_source(
  rng : @montecarlo.SingleVariate[R, G],
  process : &@processes.StochasticProcess,
  grid : @lattice.TimeGrid,
  dimension : Int32,
  seed : UInt64,
  brownian_bridge : Bool,
) -> @montecarlo.McPathSource[@montecarlo.Path] raise {
  let generator = @montecarlo.SingleVariate::make_sequence_generator(
    rng, dimension, seed,
  )
  @montecarlo.McPathSource::from_path_generator(
    @montecarlo.PathGenerator::with_time_grid(
      process, grid, generator, brownian_bridge,
    ),
  )
}

///|
fn american_engine_time_grid(
  process : &@processes.StochasticProcess,
  exercise : &@valuation.Exercise,
  time_steps : Int32,
  time_steps_per_year : Int32,
) -> @lattice.TimeGrid raise @base.QlError {
  let end_time = @processes.StochasticProcess::time(
    process,
    exercise.last_date(),
  )
  if !@base.is_null(time_steps) {
    @lattice.TimeGrid::new(end_time, time_steps)
  } else {
    let steps = (time_steps_per_year.to_double() * end_time).to_int()
    @lattice.TimeGrid::new(end_time, @cmp.maximum(steps, 1))
  }
}

///|
/// Creates an engine using the supplied single-variate random generator.
pub fn[
  R : @montecarlo.MonteCarloRngPolicy,
  G : @montecarlo.MonteCarloSequenceGenerator,
] MCAmericanEngine::with_rng(
  process : @equity.GeneralizedBlackScholesProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  antithetic_variate : Bool,
  control_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  polynomial_order : Int32,
  polynomial_type : @montecarlo.PolynomialType,
  rng : @montecarlo.SingleVariate[R, G],
  calibration_samples~ : Int32 = 2048,
  antithetic_variate_calibration? : Bool,
  seed_calibration~ : UInt64 = @base.QL_MAX_INTEGER.to_uint64(),
) -> MCAmericanEngine raise @base.QlError {
  let stochastic_process : &@processes.StochasticProcess1D = process
  let process_state = stochastic_process.stochastic_process_1d_as_process()
  let core = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  let analytic_engine = @analytic.AnalyticEuropeanEngine::new(process)
  let control_abstract : &@valuation.AbstractPricingEngine = analytic_engine
  let control_core = @instruments.OneAssetOptionEngine::core(analytic_engine)
  let control_path_pricer : (() -> (@montecarlo.Path) -> Double raise)? = if control_variate {
    Some(() => {
      path => {
        let args = core.get_arguments()
        let payoff = args.payoff.unwrap()
        let striked = @instruments.as_striked_type_payoff(payoff)
        @base.ql_require(
          striked is Some(_),
          "StrikedTypePayoff needed for control variate",
        )
        let vanilla_payoff = @instruments.PlainVanillaPayoff::new(
          @instruments.TypePayoff::option_type(striked.unwrap()),
          @instruments.StrikedTypePayoff::strike(striked.unwrap()),
        )
        let grid = american_engine_time_grid(
          process_state,
          args.exercise.unwrap(),
          time_steps,
          time_steps_per_year,
        )
        let discount = @yield.YieldTermStructure::discount_time(
          process.risk_free_rate().get(),
          grid.back(),
        )
        @valuation.Payoff::evaluate(vanilla_payoff, path.back()) * discount
      }
    })
  } else {
    None
  }
  let control_path_source : (() -> @montecarlo.McPathSource[@montecarlo.Path] raise)? = if control_variate {
    Some(fn() raise {
      let args = core.get_arguments()
      let grid = american_engine_time_grid(
        process_state,
        args.exercise.unwrap(),
        time_steps,
        time_steps_per_year,
      )
      let dimension = @processes.StochasticProcess::factors(process_state) *
        (grid.size() - 1)
      american_path_source(rng, process_state, grid, dimension, seed, false)
    })
  } else {
    None
  }
  let control_value : (() -> Double raise)? = if control_variate {
    Some(fn() raise {
      let args = core.get_arguments()
      let exercise = @valuation.EuropeanExercise::new(
        args.exercise.unwrap().last_date(),
      )
      let control_arguments = control_core.get_arguments()
      control_arguments.set_payoff(args.payoff)
      control_arguments.set_exercise(Some(exercise))
      @valuation.AbstractPricingEngine::calculate(control_abstract)
      let results = @valuation.InstrumentEngineResults::instrument_results(
        control_core.get_results(),
      )
      results.value.unwrap_or(@base.null())
    })
  } else {
    None
  }
  let state = @framework.MCLongstaffSchwartzEngineBase::new(
    core,
    process_state,
    if @base.is_null(time_steps) {
      None
    } else {
      Some(time_steps)
    },
    if @base.is_null(time_steps_per_year) {
      None
    } else {
      Some(time_steps_per_year)
    },
    false,
    antithetic_variate,
    control_variate,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    required_calibration_samples=calibration_samples,
    brownian_bridge_calibration=false,
    antithetic_variate_calibration?,
    seed_calibration?=Some(seed_calibration),
    get_exercise=args => args.exercise.unwrap(),
    lsm_path_pricer=grid => {
      let args = core.get_arguments()
      let early_exercise = args.exercise.unwrap().as_early_exercise()
      @base.ql_require(early_exercise is Some(_), "wrong exercise given")
      @base.ql_require(
        !early_exercise.unwrap().payoff_at_expiry(),
        "payoff at expiry not handled",
      )
      let payoff = args.payoff.unwrap()
      let path_pricer = AmericanPathPricer::new(
        payoff, polynomial_order, polynomial_type,
      )
      let early_exercise_pricer = @montecarlo.EarlyExercisePathPricer::new(
        call=(path, t) => path_pricer.operator(path, t),
        state=(path, t) => path_pricer.state(path, t),
        basis_system=() => path_pricer.basis_system(),
      )
      @montecarlo.LongstaffSchwartzPathPricer::new(
        grid,
        early_exercise_pricer,
        process.risk_free_rate().get(),
      )
    },
    make_calibration_source=(process, grid, dimension, seed, bridge) => {
      american_path_source(rng, process, grid, dimension, seed, bridge)
    },
    make_pricing_source=(process, grid, dimension, seed, bridge) => {
      american_path_source(rng, process, grid, dimension, seed, bridge)
    },
    new_statistics=() => @statistics.GeneralStatistics::new(),
    samples=statistics => statistics.samples(),
    mean=statistics => statistics.mean(),
    error_estimate=statistics => statistics.error_estimate(),
    accumulate=(statistics, value, weight) => statistics.add(value, weight~),
    allows_error_estimate=rng.allows_error_estimate(),
    control_path_pricer?,
    control_path_source?,
    control_pricing_engine?=if control_variate {
      Some(control_abstract)
    } else {
      None
    },
    control_value?,
  )
  { state, core, control_enabled: control_variate, }
}

///|
/// Creates the default pseudo-random American engine specialization.
pub fn MCAmericanEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  antithetic_variate : Bool,
  control_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  polynomial_order : Int32,
  polynomial_type : @montecarlo.PolynomialType,
  calibration_samples~ : Int32 = 2048,
  antithetic_variate_calibration? : Bool,
  seed_calibration~ : UInt64 = @base.QL_MAX_INTEGER.to_uint64(),
) -> MCAmericanEngine raise @base.QlError {
  MCAmericanEngine::with_rng(
    process,
    time_steps,
    time_steps_per_year,
    antithetic_variate,
    control_variate,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    polynomial_order,
    polynomial_type,
    @montecarlo.SingleVariate::pseudo_random(),
    calibration_samples~,
    antithetic_variate_calibration?,
    seed_calibration~,
  )
}

///|
pub impl @observe.Observable for MCAmericanEngine with fn node(self) {
  @observe.Observable::node(self.state)
}

///|
pub impl @valuation.AbstractPricingEngine for MCAmericanEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for MCAmericanEngine with fn calculate(
  self,
) raise {
  @framework.MCLongstaffSchwartzEngineBase::calculate(self.state)
  if self.control_enabled {
    let results = @valuation.InstrumentEngineResults::instrument_results(
      self.core.get_results(),
    )
    results.set_values(
      value?=Some(@cmp.maximum(results.value.unwrap_or(0.0), 0.0)),
      error_estimate?=results.error_estimate,
      valuation_date?=results.valuation_date,
    )
  }
}

///|
pub impl @instruments.OneAssetOptionEngine for MCAmericanEngine with fn core(
  self,
) {
  self.core
}

///|
pub impl @valuation.AbstractPricingEngine for MCAmericanEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
/// Builder for a Monte Carlo American option engine.
pub struct MakeMCAmericanEngine[R, G] {
  priv process : @equity.GeneralizedBlackScholesProcess
  priv rng : @montecarlo.SingleVariate[R, G]
  priv mut steps : Int32?
  priv mut steps_per_year : Int32?
  priv mut samples : Int32?
  priv mut tolerance : Double?
  priv mut max_samples : Int32
  priv mut seed : UInt64
  priv mut antithetic_variate : Bool
  priv mut control_variate : Bool
  priv mut calibration_samples : Int32
  priv mut antithetic_variate_calibration : Bool?
  priv mut seed_calibration : UInt64
  priv mut polynomial_order : Int32
  priv mut polynomial_type : @montecarlo.PolynomialType
}

///|
pub fn MakeMCAmericanEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> MakeMCAmericanEngine[
  @randomnumbers.GenericPseudoRandom[
    @randomnumbers.MersenneTwisterUniformRng,
    @distributions.InverseCumulativeNormal,
  ],
  @montecarlo.PseudoRandomRsgType,
] {
  MakeMCAmericanEngine::with_rng(
    process,
    @montecarlo.SingleVariate::pseudo_random(),
  )
}

///|
pub fn[R, G] MakeMCAmericanEngine::with_rng(
  process : @equity.GeneralizedBlackScholesProcess,
  rng : @montecarlo.SingleVariate[R, G],
) -> MakeMCAmericanEngine[R, G] {
  {
    process,
    rng,
    steps: None,
    steps_per_year: None,
    samples: None,
    tolerance: None,
    max_samples: @base.null(),
    seed: 0,
    antithetic_variate: false,
    control_variate: false,
    calibration_samples: 2048,
    antithetic_variate_calibration: None,
    seed_calibration: @base.QL_MAX_INTEGER.to_uint64(),
    polynomial_order: 2,
    polynomial_type: Monomial,
  }
}

///|
pub fn[R, G] MakeMCAmericanEngine::withSteps(
  self : Self[R, G],
  steps : Int32,
) -> Self[R, G] {
  self.steps = Some(steps)
  self
}

///|
pub fn[R, G] MakeMCAmericanEngine::withStepsPerYear(
  self : Self[R, G],
  steps : Int32,
) -> Self[R, G] {
  self.steps_per_year = Some(steps)
  self
}

///|
pub fn[R, G] MakeMCAmericanEngine::withSamples(
  self : Self[R, G],
  samples : Int32,
) -> Self[R, G] raise @base.QlError {
  @base.ql_require(self.tolerance is None, "tolerance already set")
  self.samples = Some(samples)
  self
}

///|
pub fn[R : @montecarlo.MonteCarloRngPolicy, G] MakeMCAmericanEngine::withAbsoluteTolerance(
  self : Self[R, G],
  tolerance : Double,
) -> Self[R, G] raise @base.QlError {
  @base.ql_require(self.samples is None, "number of samples already set")
  @base.ql_require(
    self.rng.allows_error_estimate(),
    "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = Some(tolerance)
  self
}

///|
pub fn[R, G] MakeMCAmericanEngine::withMaxSamples(
  self : Self[R, G],
  samples : Int32,
) -> Self[R, G] {
  self.max_samples = samples
  self
}

///|
pub fn[R, G] MakeMCAmericanEngine::withSeed(
  self : Self[R, G],
  seed : UInt64,
) -> Self[R, G] {
  self.seed = seed
  self
}

///|
pub fn[R, G] MakeMCAmericanEngine::withAntitheticVariate(
  self : Self[R, G],
  enabled~ : Bool = true,
) -> Self[R, G] {
  self.antithetic_variate = enabled
  self
}

///|
pub fn[R, G] MakeMCAmericanEngine::withControlVariate(
  self : Self[R, G],
  enabled~ : Bool = true,
) -> Self[R, G] {
  self.control_variate = enabled
  self
}

///|
pub fn[R, G] MakeMCAmericanEngine::withCalibrationSamples(
  self : Self[R, G],
  samples : Int32,
) -> Self[R, G] {
  self.calibration_samples = samples
  self
}

///|
pub fn[R, G] MakeMCAmericanEngine::withAntitheticVariateCalibration(
  self : Self[R, G],
  enabled~ : Bool = true,
) -> Self[R, G] {
  self.antithetic_variate_calibration = Some(enabled)
  self
}

///|
pub fn[R, G] MakeMCAmericanEngine::withSeedCalibration(
  self : Self[R, G],
  seed : UInt64,
) -> Self[R, G] {
  self.seed_calibration = seed
  self
}

///|
pub fn[R, G] MakeMCAmericanEngine::withPolynomialOrder(
  self : Self[R, G],
  order : Int32,
) -> Self[R, G] {
  self.polynomial_order = order
  self
}

///|
pub fn[R, G] MakeMCAmericanEngine::withBasisSystem(
  self : Self[R, G],
  polynomial_type : @montecarlo.PolynomialType,
) -> Self[R, G] {
  self.polynomial_type = polynomial_type
  self
}

///|
pub fn[
  R : @montecarlo.MonteCarloRngPolicy,
  G : @montecarlo.MonteCarloSequenceGenerator,
] MakeMCAmericanEngine::operator(
  self : Self[R, G],
) -> MCAmericanEngine raise @base.QlError {
  @base.ql_require(
    self.steps is Some(_) || self.steps_per_year is Some(_),
    "number of steps not given",
  )
  @base.ql_require(
    !(self.steps is Some(_) && self.steps_per_year is Some(_)),
    "number of steps overspecified",
  )
  MCAmericanEngine::with_rng(
    self.process,
    self.steps.unwrap_or(@base.null()),
    self.steps_per_year.unwrap_or(@base.null()),
    self.antithetic_variate,
    self.control_variate,
    self.samples.unwrap_or(@base.null()),
    self.tolerance.unwrap_or(@base.null()),
    self.max_samples,
    self.seed,
    self.polynomial_order,
    self.polynomial_type,
    self.rng,
    calibration_samples=self.calibration_samples,
    antithetic_variate_calibration?=self.antithetic_variate_calibration,
    seed_calibration=self.seed_calibration,
  )
}
