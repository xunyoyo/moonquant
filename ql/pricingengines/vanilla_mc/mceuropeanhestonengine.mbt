// Ported from QuantLib v1.44 ql/pricingengines/vanilla/mceuropeanhestonengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 Klaus Spanderen
// Copyright (C) 2007 StatPro Italia srl

///|
/// Heston-like processes accepted by the C++ process template parameter.
pub(open) trait MCHestonProcess: @processes.StochasticProcess {
  fn risk_free_rate(Self) -> @observe.Handle[&@yield.YieldTermStructure]
}

///|
pub impl MCHestonProcess for @heston.HestonProcess with fn risk_free_rate(self) {
  self.risk_free_rate()
}

///|
/// Monte Carlo path pricer for a European option under a Heston process.
pub struct EuropeanHestonPathPricer {
  payoff : @instruments.PlainVanillaPayoff
  discount : Double
}

///|
pub fn EuropeanHestonPathPricer::new(
  option_type : @instruments.OptionType,
  strike : Double,
  discount : Double,
) -> EuropeanHestonPathPricer raise @base.QlError {
  @base.ql_require(strike >= 0.0, "strike less than zero not allowed")
  {
    payoff: @instruments.PlainVanillaPayoff::new(option_type, strike),
    discount,
  }
}

///|
pub fn EuropeanHestonPathPricer::operator(
  self : EuropeanHestonPathPricer,
  multi_path : @montecarlo.MultiPath,
) -> Double raise @base.QlError {
  @base.ql_require(multi_path.path_size() > 0, "the path cannot be empty")
  @base.ql_wrap(() => {
    @valuation.Payoff::evaluate(self.payoff, multi_path.get(0).back())
  }) *
  self.discount
}

///|
/// Monte Carlo engine for European vanilla options under a Heston process.
pub struct MCEuropeanHestonEngine {
  state : MCVanillaEngineState[
    @montecarlo.MultiPath,
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
    @statistics.GeneralStatistics,
  ]
}

///|
fn heston_path_source(
  low_discrepancy : Bool,
  dimensions : Int32,
  seed : UInt64,
  process : &@processes.StochasticProcess,
  grid : @lattice.TimeGrid,
  _brownian_bridge : Bool,
) -> @montecarlo.McPathSource[@montecarlo.MultiPath] raise {
  if low_discrepancy {
    let generator = @randomnumbers.low_discrepancy().make_sequence_generator(
      dimensions,
      seed~,
    )
    @montecarlo.McPathSource::from_multi_path_generator(
      @montecarlo.MultiPathGenerator::new(process, grid, generator),
    )
  } else {
    let generator = @randomnumbers.pseudo_random().make_sequence_generator(
      dimensions,
      seed~,
    )
    @montecarlo.McPathSource::from_multi_path_generator(
      @montecarlo.MultiPathGenerator::new(process, grid, generator),
    )
  }
}

///|
fn heston_hooks(
  process : &MCHestonProcess,
  configuration : MCVanillaEngineBase,
  low_discrepancy : Bool,
  custom_path_source_policy : MCPathSourcePolicy[@montecarlo.MultiPath]?,
) -> MCVanillaEngineHooks[
  @montecarlo.MultiPath,
  @valuation.OptionArguments,
  @statistics.GeneralStatistics,
] {
  {
    get_exercise: arguments => arguments.exercise.unwrap(),
    make_path_source: match custom_path_source_policy {
      Some(policy) => policy.make_source
      None =>
        (dimensions, seed, process, grid, brownian_bridge) => {
          heston_path_source(
            low_discrepancy, dimensions, seed, process, grid, brownian_bridge,
          )
        }
    },
    path_pricer: arguments => {
      let payoff = match arguments.payoff {
        Some(payoff) =>
          match @instruments.as_striked_type_payoff(payoff) {
            Some(payoff) => payoff
            None => @base.ql_fail("non-plain payoff given")
          }
        None => @base.ql_fail("non-plain payoff given")
      }
      @base.ql_require(
        @instruments.StrikedTypePayoff::payoff_kind(payoff) ==
        @instruments.PlainVanilla,
        "non-plain payoff given",
      )
      let exercise = arguments.exercise.unwrap()
      let grid = configuration.time_grid(exercise)
      let discount = @yield.YieldTermStructure::discount_time(
        process.risk_free_rate().get(),
        grid.back(),
      )
      let pricer = EuropeanHestonPathPricer::new(
        @instruments.TypePayoff::option_type(payoff),
        @instruments.StrikedTypePayoff::strike(payoff),
        discount,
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
pub fn MCEuropeanHestonEngine::new(
  process : &MCHestonProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  low_discrepancy~ : Bool = false,
  path_source_policy? : MCPathSourcePolicy[@montecarlo.MultiPath],
) -> MCEuropeanHestonEngine raise @base.QlError {
  let process_ref : &@processes.StochasticProcess = process
  let configuration = MCVanillaEngineBase::new(
    process_ref, time_steps, time_steps_per_year, false, antithetic_variate, false,
    required_samples, required_tolerance, max_samples, seed,
  )
  let core = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  let state = MCVanillaEngineState::for_vanilla_option(
    configuration,
    core,
    heston_hooks(process, configuration, low_discrepancy, path_source_policy),
  )
  { state, }
}

///|
/// Builder for the Monte Carlo Heston European engine.
pub struct MakeMCEuropeanHestonEngine {
  process : &MCHestonProcess
  mut steps : Int32?
  mut steps_per_year : Int32?
  mut samples : Int32?
  mut tolerance : Double?
  mut max_samples : Int32
  mut seed : UInt64
  mut antithetic_variate : Bool
  mut low_discrepancy : Bool
  mut path_source_policy : MCPathSourcePolicy[@montecarlo.MultiPath]?
}

///|
pub fn MakeMCEuropeanHestonEngine::new(
  process : &MCHestonProcess,
) -> MakeMCEuropeanHestonEngine {
  {
    process,
    steps: None,
    steps_per_year: None,
    samples: None,
    tolerance: None,
    max_samples: @base.null(),
    seed: 0,
    antithetic_variate: false,
    low_discrepancy: false,
    path_source_policy: None,
  }
}

///|
pub fn MakeMCEuropeanHestonEngine::with_steps(
  self : MakeMCEuropeanHestonEngine,
  steps : Int32,
) -> MakeMCEuropeanHestonEngine raise @base.QlError {
  @base.ql_require(
    self.steps_per_year is None,
    "number of steps per year already set",
  )
  self.steps = Some(steps)
  self
}

///|
pub fn MakeMCEuropeanHestonEngine::with_steps_per_year(
  self : MakeMCEuropeanHestonEngine,
  steps : Int32,
) -> MakeMCEuropeanHestonEngine raise @base.QlError {
  @base.ql_require(self.steps is None, "number of steps already set")
  self.steps_per_year = Some(steps)
  self
}

///|
pub fn MakeMCEuropeanHestonEngine::with_samples(
  self : MakeMCEuropeanHestonEngine,
  samples : Int32,
) -> MakeMCEuropeanHestonEngine raise @base.QlError {
  @base.ql_require(self.tolerance is None, "tolerance already set")
  self.samples = Some(samples)
  self
}

///|
pub fn MakeMCEuropeanHestonEngine::with_absolute_tolerance(
  self : MakeMCEuropeanHestonEngine,
  tolerance : Double,
) -> MakeMCEuropeanHestonEngine raise @base.QlError {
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
pub fn MakeMCEuropeanHestonEngine::with_max_samples(
  self : MakeMCEuropeanHestonEngine,
  samples : Int32,
) -> MakeMCEuropeanHestonEngine {
  self.max_samples = samples
  self
}

///|
pub fn MakeMCEuropeanHestonEngine::with_seed(
  self : MakeMCEuropeanHestonEngine,
  seed : UInt64,
) -> MakeMCEuropeanHestonEngine {
  self.seed = seed
  self
}

///|
pub fn MakeMCEuropeanHestonEngine::with_antithetic_variate(
  self : MakeMCEuropeanHestonEngine,
  enabled~ : Bool = true,
) -> MakeMCEuropeanHestonEngine {
  self.antithetic_variate = enabled
  self
}

///|
pub fn MakeMCEuropeanHestonEngine::with_low_discrepancy(
  self : MakeMCEuropeanHestonEngine,
) -> MakeMCEuropeanHestonEngine raise @base.QlError {
  @base.ql_require(
    self.tolerance is None,
    "chosen random generator policy does not allow an error estimate",
  )
  self.low_discrepancy = true
  self.path_source_policy = None
  self
}

///|
pub fn MakeMCEuropeanHestonEngine::with_pseudo_random(
  self : MakeMCEuropeanHestonEngine,
) -> MakeMCEuropeanHestonEngine {
  self.low_discrepancy = false
  self.path_source_policy = None
  self
}

///|
pub fn MakeMCEuropeanHestonEngine::with_path_source_policy(
  self : MakeMCEuropeanHestonEngine,
  policy : MCPathSourcePolicy[@montecarlo.MultiPath],
) -> MakeMCEuropeanHestonEngine raise @base.QlError {
  @base.ql_require(
    self.tolerance is None || policy.allows_error_estimate,
    "chosen random generator policy does not allow an error estimate",
  )
  self.path_source_policy = Some(policy)
  self
}

///|
pub fn MakeMCEuropeanHestonEngine::operator(
  self : MakeMCEuropeanHestonEngine,
) -> MCEuropeanHestonEngine raise @base.QlError {
  @base.ql_require(
    self.steps is Some(_) || self.steps_per_year is Some(_),
    "number of steps not given",
  )
  let allows_error_estimate = self.path_source_policy
    .map(policy => policy.allows_error_estimate)
    .unwrap_or(!self.low_discrepancy)
  @base.ql_require(
    self.tolerance is None || allows_error_estimate,
    "chosen random generator policy does not allow an error estimate",
  )
  MCEuropeanHestonEngine::new(
    self.process,
    self.steps.unwrap_or(@base.null()),
    self.steps_per_year.unwrap_or(@base.null()),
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
pub impl @observe.Observable for MCEuropeanHestonEngine with fn node(self) {
  @observe.Observable::node(self.state)
}

///|
pub impl @valuation.AbstractPricingEngine for MCEuropeanHestonEngine with fn reset(
  self,
) {
  @valuation.AbstractPricingEngine::reset(self.state)
}

///|
pub impl @valuation.AbstractPricingEngine for MCEuropeanHestonEngine with fn calculate(
  self,
) raise {
  @valuation.AbstractPricingEngine::calculate(self.state)
}

///|
pub impl MCVanillaEngine for MCEuropeanHestonEngine with fn mc_engine(self) {
  self.state
}

///|
pub impl @instruments.OneAssetOptionEngine for MCEuropeanHestonEngine with fn core(
  self,
) {
  self.state.core
}

///|
pub impl @valuation.AbstractPricingEngine for MCEuropeanHestonEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
