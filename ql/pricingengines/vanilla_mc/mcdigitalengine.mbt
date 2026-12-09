// Ported from QuantLib v1.44 ql/pricingengines/vanilla/mcdigitalengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/mcdigitalengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2003 Neil Firth
// Copyright (C) 2007 StatPro Italia srl
// Copyright (C) 2004 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Processes accepted by the C++ generalized Black-Scholes engine template.
pub(open) trait MCBlackScholesProcess: @processes.StochasticProcess1D {
  fn risk_free_rate(Self) -> @observe.Handle[&@yield.YieldTermStructure]
}

///|
pub impl MCBlackScholesProcess for @equity.GeneralizedBlackScholesProcess with fn risk_free_rate(
  self,
) {
  self.risk_free_rate()
}

///|
pub impl MCBlackScholesProcess for @equity.BlackScholesMertonProcess with fn risk_free_rate(
  self,
) {
  self.risk_free_rate()
}

///|
pub impl MCBlackScholesProcess for @equity.BlackScholesProcess with fn risk_free_rate(
  self,
) {
  self.risk_free_rate()
}

///|
pub impl MCBlackScholesProcess for @equity.BlackProcess with fn risk_free_rate(
  self,
) {
  self.risk_free_rate()
}

///|
pub impl MCBlackScholesProcess for @equity.GarmanKohlagenProcess with fn risk_free_rate(
  self,
) {
  self.risk_free_rate()
}

///|
/// Path pricer for a cash-or-nothing American digital option.
pub struct DigitalPathPricer {
  payoff : @instruments.CashOrNothingPayoff
  exercise : @valuation.AmericanExercise
  discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  process : &@processes.StochasticProcess1D
  sequence_generator : &@randomnumbers.UniformRsg
}

///|
pub fn DigitalPathPricer::new(
  payoff : @instruments.CashOrNothingPayoff,
  exercise : @valuation.AmericanExercise,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  process : &@processes.StochasticProcess1D,
  sequence_generator : &@randomnumbers.UniformRsg,
) -> DigitalPathPricer {
  { payoff, exercise, discount_curve, process, sequence_generator, }
}

///|
pub fn DigitalPathPricer::operator(
  self : DigitalPathPricer,
  path : @montecarlo.Path,
) -> Double raise @base.QlError {
  let n = path.length()
  @base.ql_require(n > 1, "the path cannot be empty")
  let mut log_asset_price = @math.ln(path.front())
  let time_grid = path.time_grid()
  let uniforms = self.sequence_generator.next_sequence().value
  @base.ql_require(
    uniforms.length() >= n - 1,
    "uniform sequence too short for the path",
  )
  let log_strike = @math.ln(@instruments.StrikedTypePayoff::strike(self.payoff))
  let option_type = @instruments.TypePayoff::option_type(self.payoff)
  for i in 0..<(n - 1) {
    let x = @math.ln(path.get(i + 1) / path.get(i))
    let underlying = @math.exp(log_asset_price)
    let vol = @processes.StochasticProcess1D::diffusion(
      self.process,
      time_grid.get(i + 1),
      underlying,
    )
    let dt = time_grid.dt(i)
    let hit = match option_type {
      Call => {
        let y = log_asset_price +
          0.5 *
          (
            x +
            (x * x - 2.0 * vol * vol * dt * @math.ln(1.0 - uniforms[i])).sqrt()
          )
        y >= log_strike
      }
      Put => {
        let y = log_asset_price +
          0.5 *
          (x - (x * x - 2.0 * vol * vol * dt * @math.ln(uniforms[i])).sqrt())
        y <= log_strike
      }
    }
    if hit {
      let payment_time = if @valuation.EarlyExercise::payoff_at_expiry(
          self.exercise,
        ) {
        time_grid.back()
      } else {
        time_grid.get(i + 1)
      }
      return self.payoff.cash_payoff() *
        @yield.YieldTermStructure::discount_time(
          self.discount_curve.get(),
          payment_time,
        )
    }
    log_asset_price += x
  }
  0.0
}

///|
/// Monte Carlo engine for cash-or-nothing American digital options.
pub struct MCDigitalEngine {
  state : MCVanillaEngineState[
    @montecarlo.Path,
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
    @statistics.GeneralStatistics,
  ]
}

///|
fn digital_hooks(
  process : &MCBlackScholesProcess,
  configuration : MCVanillaEngineBase,
  low_discrepancy : Bool,
  custom_path_source_policy : MCPathSourcePolicy[@montecarlo.Path]?,
) -> MCVanillaEngineHooks[
  @montecarlo.Path,
  @valuation.OptionArguments,
  @statistics.GeneralStatistics,
] {
  let process_1d : &@processes.StochasticProcess1D = process
  {
    get_exercise: arguments => arguments.exercise.unwrap(),
    make_path_source: match custom_path_source_policy {
      Some(policy) => policy.make_source
      None =>
        (dimensions, seed, process, grid, brownian_bridge) => {
          european_path_source(
            low_discrepancy, dimensions, seed, process, grid, brownian_bridge,
          )
        }
    },
    path_pricer: arguments => {
      let payoff = match arguments.payoff {
        Some(payoff) =>
          match @instruments.as_cash_or_nothing_payoff(payoff) {
            Some(payoff) => payoff
            None => @base.ql_fail("wrong payoff given")
          }
        None => @base.ql_fail("wrong payoff given")
      }
      let exercise = match arguments.exercise {
        Some(exercise) =>
          match exercise.as_american_exercise() {
            Some(exercise) => exercise
            None => @base.ql_fail("wrong exercise given")
          }
        None => @base.ql_fail("wrong exercise given")
      }
      let grid = configuration.time_grid(exercise)
      // Bridge crossings use a separate uniform sequence with a fixed seed.
      let generator = @randomnumbers.RandomSequenceGenerator::new(
        grid.size() - 1,
        @randomnumbers.MersenneTwisterUniformRng::new(seed=76UL),
      )
      let pricer = DigitalPathPricer::new(
        payoff,
        exercise,
        process.risk_free_rate(),
        process_1d,
        generator,
      )
      path => pricer.operator(path)
    },
    new_statistics: () => @statistics.GeneralStatistics::new(),
    samples: statistics => statistics.samples(),
    mean: statistics => statistics.mean(),
    error_estimate: statistics => statistics.error_estimate(),
    accumulate: (statistics, value, weight) => statistics.add(value, weight~),
    allows_error_estimate: custom_path_source_policy
    .map(policy => policy.allows_error_estimate)
    .unwrap_or(!low_discrepancy),
    time_grid: None,
    path_source: None,
    control_pricing_engine: None,
    control_value: None,
    control_path_pricer: None,
    control_path_source: None,
  }
}

///|
pub fn MCDigitalEngine::new(
  process : &MCBlackScholesProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  low_discrepancy~ : Bool = false,
  path_source_policy? : MCPathSourcePolicy[@montecarlo.Path],
) -> MCDigitalEngine raise @base.QlError {
  let process_1d : &@processes.StochasticProcess1D = process
  let configuration = MCVanillaEngineBase::new(
    process_1d.stochastic_process_1d_as_process(),
    time_steps,
    time_steps_per_year,
    brownian_bridge,
    antithetic_variate,
    false,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
  )
  let core = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  let state = MCVanillaEngineState::for_vanilla_option(
    configuration,
    core,
    digital_hooks(process, configuration, low_discrepancy, path_source_policy),
  )
  { state, }
}

///|
/// Builder for the Monte Carlo digital option engine.
pub struct MakeMCDigitalEngine {
  process : &MCBlackScholesProcess
  mut steps : Int32?
  mut steps_per_year : Int32?
  mut samples : Int32?
  mut tolerance : Double?
  mut max_samples : Int32
  mut seed : UInt64
  mut brownian_bridge : Bool
  mut antithetic_variate : Bool
  mut low_discrepancy : Bool
  mut path_source_policy : MCPathSourcePolicy[@montecarlo.Path]?
}

///|
pub fn MakeMCDigitalEngine::new(
  process : &MCBlackScholesProcess,
) -> MakeMCDigitalEngine {
  {
    process,
    steps: None,
    steps_per_year: None,
    samples: None,
    tolerance: None,
    max_samples: @base.null(),
    seed: 0,
    brownian_bridge: false,
    antithetic_variate: false,
    low_discrepancy: false,
    path_source_policy: None,
  }
}

///|
pub fn MakeMCDigitalEngine::with_steps(
  self : MakeMCDigitalEngine,
  steps : Int32,
) -> MakeMCDigitalEngine {
  self.steps = Some(steps)
  self
}

///|
pub fn MakeMCDigitalEngine::with_steps_per_year(
  self : MakeMCDigitalEngine,
  steps : Int32,
) -> MakeMCDigitalEngine {
  self.steps_per_year = Some(steps)
  self
}

///|
pub fn MakeMCDigitalEngine::with_brownian_bridge(
  self : MakeMCDigitalEngine,
  enabled~ : Bool = true,
) -> MakeMCDigitalEngine {
  self.brownian_bridge = enabled
  self
}

///|
pub fn MakeMCDigitalEngine::with_samples(
  self : MakeMCDigitalEngine,
  samples : Int32,
) -> MakeMCDigitalEngine raise @base.QlError {
  @base.ql_require(self.tolerance is None, "tolerance already set")
  self.samples = Some(samples)
  self
}

///|
pub fn MakeMCDigitalEngine::with_absolute_tolerance(
  self : MakeMCDigitalEngine,
  tolerance : Double,
) -> MakeMCDigitalEngine raise @base.QlError {
  @base.ql_require(self.samples is None, "number of samples already set")
  @base.ql_require(
    self.path_source_policy
    .map(policy => policy.allows_error_estimate)
    .unwrap_or(!self.low_discrepancy),
    "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = Some(tolerance)
  self
}

///|
pub fn MakeMCDigitalEngine::with_max_samples(
  self : MakeMCDigitalEngine,
  samples : Int32,
) -> MakeMCDigitalEngine {
  self.max_samples = samples
  self
}

///|
pub fn MakeMCDigitalEngine::with_seed(
  self : MakeMCDigitalEngine,
  seed : UInt64,
) -> MakeMCDigitalEngine {
  self.seed = seed
  self
}

///|
pub fn MakeMCDigitalEngine::with_antithetic_variate(
  self : MakeMCDigitalEngine,
  enabled~ : Bool = true,
) -> MakeMCDigitalEngine {
  self.antithetic_variate = enabled
  self
}

///|
pub fn MakeMCDigitalEngine::with_low_discrepancy(
  self : MakeMCDigitalEngine,
) -> MakeMCDigitalEngine raise @base.QlError {
  @base.ql_require(
    self.tolerance is None,
    "chosen random generator policy does not allow an error estimate",
  )
  self.low_discrepancy = true
  self.path_source_policy = None
  self
}

///|
pub fn MakeMCDigitalEngine::with_pseudo_random(
  self : MakeMCDigitalEngine,
) -> MakeMCDigitalEngine {
  self.low_discrepancy = false
  self.path_source_policy = None
  self
}

///|
pub fn MakeMCDigitalEngine::with_path_source_policy(
  self : MakeMCDigitalEngine,
  policy : MCPathSourcePolicy[@montecarlo.Path],
) -> MakeMCDigitalEngine raise @base.QlError {
  @base.ql_require(
    self.tolerance is None || policy.allows_error_estimate,
    "chosen random generator policy does not allow an error estimate",
  )
  self.path_source_policy = Some(policy)
  self
}

///|
pub fn MakeMCDigitalEngine::operator(
  self : MakeMCDigitalEngine,
) -> MCDigitalEngine raise @base.QlError {
  @base.ql_require(
    self.steps is Some(_) || self.steps_per_year is Some(_),
    "number of steps not given",
  )
  @base.ql_require(
    !(self.steps is Some(_) && self.steps_per_year is Some(_)),
    "number of steps overspecified",
  )
  let allows_error_estimate = self.path_source_policy
    .map(policy => policy.allows_error_estimate)
    .unwrap_or(!self.low_discrepancy)
  @base.ql_require(
    self.tolerance is None || allows_error_estimate,
    "chosen random generator policy does not allow an error estimate",
  )
  MCDigitalEngine::new(
    self.process,
    self.steps.unwrap_or(@base.null()),
    self.steps_per_year.unwrap_or(@base.null()),
    self.brownian_bridge,
    self.antithetic_variate,
    self.samples.unwrap_or(@base.null()),
    self.tolerance.unwrap_or(@base.null()),
    self.max_samples,
    self.seed,
    low_discrepancy=self.low_discrepancy,
    path_source_policy?=self.path_source_policy,
  )
}

///|
pub impl @observe.Observable for MCDigitalEngine with fn node(self) {
  @observe.Observable::node(self.state)
}

///|
pub impl @valuation.AbstractPricingEngine for MCDigitalEngine with fn reset(
  self,
) {
  @valuation.AbstractPricingEngine::reset(self.state)
}

///|
pub impl @valuation.AbstractPricingEngine for MCDigitalEngine with fn calculate(
  self,
) raise {
  @valuation.AbstractPricingEngine::calculate(self.state)
}

///|
pub impl MCVanillaEngine for MCDigitalEngine with fn mc_engine(self) {
  self.state
}

///|
pub impl @instruments.OneAssetOptionEngine for MCDigitalEngine with fn core(
  self,
) {
  self.state.core
}

///|
pub impl @valuation.AbstractPricingEngine for MCDigitalEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
