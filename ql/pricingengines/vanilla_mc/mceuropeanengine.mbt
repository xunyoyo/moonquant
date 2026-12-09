// Ported from QuantLib v1.44 ql/pricingengines/vanilla/mceuropeanengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2007, 2008 StatPro Italia srl

///|
/// Monte Carlo path pricer for a European vanilla option.
pub struct EuropeanPathPricer {
  payoff : @instruments.PlainVanillaPayoff
  discount : Double
}

///|
pub fn EuropeanPathPricer::new(
  option_type : @instruments.OptionType,
  strike : Double,
  discount : Double,
) -> EuropeanPathPricer raise @base.QlError {
  @base.ql_require(strike >= 0.0, "strike less than zero not allowed")
  {
    payoff: @instruments.PlainVanillaPayoff::new(option_type, strike),
    discount,
  }
}

///|
pub fn EuropeanPathPricer::operator(
  self : EuropeanPathPricer,
  path : @montecarlo.Path,
) -> Double raise @base.QlError {
  @base.ql_require(!path.empty(), "the path cannot be empty")
  @base.ql_wrap(() => @valuation.Payoff::evaluate(self.payoff, path.back())) *
  self.discount
}

///|
/// Monte Carlo engine for European vanilla options.
pub struct MCEuropeanEngine {
  state : MCVanillaEngineState[
    @montecarlo.Path,
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
    @statistics.GeneralStatistics,
  ]
}

///|
fn european_path_source(
  low_discrepancy : Bool,
  dimensions : Int32,
  seed : UInt64,
  process : &@processes.StochasticProcess,
  grid : @lattice.TimeGrid,
  brownian_bridge : Bool,
) -> @montecarlo.McPathSource[@montecarlo.Path] raise {
  if low_discrepancy {
    let generator = @randomnumbers.low_discrepancy().make_sequence_generator(
      dimensions,
      seed~,
    )
    @montecarlo.McPathSource::from_path_generator(
      @montecarlo.PathGenerator::with_time_grid(
        process, grid, generator, brownian_bridge,
      ),
    )
  } else {
    let generator = @randomnumbers.pseudo_random().make_sequence_generator(
      dimensions,
      seed~,
    )
    @montecarlo.McPathSource::from_path_generator(
      @montecarlo.PathGenerator::with_time_grid(
        process, grid, generator, brownian_bridge,
      ),
    )
  }
}

///|
/// Supplies a path source and its RNG error-estimate capability.
pub(all) struct MCPathSourcePolicy[PathType] {
  make_source : (
    Int32,
    UInt64,
    &@processes.StochasticProcess,
    @lattice.TimeGrid,
    Bool,
  ) -> @montecarlo.McPathSource[PathType] raise
  allows_error_estimate : Bool
}

///|
fn european_hooks(
  process : &MCBlackScholesProcess,
  configuration : MCVanillaEngineBase,
  low_discrepancy : Bool,
  custom_path_source_policy : MCPathSourcePolicy[@montecarlo.Path]?,
) -> MCVanillaEngineHooks[
  @montecarlo.Path,
  @valuation.OptionArguments,
  @statistics.GeneralStatistics,
] {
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
      let pricer = EuropeanPathPricer::new(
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
pub fn MCEuropeanEngine::new(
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
) -> MCEuropeanEngine raise @base.QlError {
  let process_1d : &@processes.StochasticProcess1D = process
  let process_view = process_1d.stochastic_process_1d_as_process()
  let configuration = MCVanillaEngineBase::new(
    process_view, time_steps, time_steps_per_year, brownian_bridge, antithetic_variate,
    false, required_samples, required_tolerance, max_samples, seed,
  )
  let core = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  let state = MCVanillaEngineState::for_vanilla_option(
    configuration,
    core,
    european_hooks(process, configuration, low_discrepancy, path_source_policy),
  )
  { state, }
}

///|
/// Builder for the Monte Carlo European option engine.
pub struct MakeMCEuropeanEngine {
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
pub fn MakeMCEuropeanEngine::new(
  process : &MCBlackScholesProcess,
) -> MakeMCEuropeanEngine {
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
pub fn MakeMCEuropeanEngine::with_steps(
  self : MakeMCEuropeanEngine,
  steps : Int32,
) -> MakeMCEuropeanEngine {
  self.steps = Some(steps)
  self
}

///|
pub fn MakeMCEuropeanEngine::with_steps_per_year(
  self : MakeMCEuropeanEngine,
  steps : Int32,
) -> MakeMCEuropeanEngine {
  self.steps_per_year = Some(steps)
  self
}

///|
pub fn MakeMCEuropeanEngine::with_brownian_bridge(
  self : MakeMCEuropeanEngine,
  enabled~ : Bool = true,
) -> MakeMCEuropeanEngine {
  self.brownian_bridge = enabled
  self
}

///|
pub fn MakeMCEuropeanEngine::with_samples(
  self : MakeMCEuropeanEngine,
  samples : Int32,
) -> MakeMCEuropeanEngine raise @base.QlError {
  @base.ql_require(self.tolerance is None, "tolerance already set")
  self.samples = Some(samples)
  self
}

///|
pub fn MakeMCEuropeanEngine::with_absolute_tolerance(
  self : MakeMCEuropeanEngine,
  tolerance : Double,
) -> MakeMCEuropeanEngine raise @base.QlError {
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
pub fn MakeMCEuropeanEngine::with_max_samples(
  self : MakeMCEuropeanEngine,
  samples : Int32,
) -> MakeMCEuropeanEngine {
  self.max_samples = samples
  self
}

///|
pub fn MakeMCEuropeanEngine::with_seed(
  self : MakeMCEuropeanEngine,
  seed : UInt64,
) -> MakeMCEuropeanEngine {
  self.seed = seed
  self
}

///|
pub fn MakeMCEuropeanEngine::with_antithetic_variate(
  self : MakeMCEuropeanEngine,
  enabled~ : Bool = true,
) -> MakeMCEuropeanEngine {
  self.antithetic_variate = enabled
  self
}

///|
pub fn MakeMCEuropeanEngine::with_low_discrepancy(
  self : MakeMCEuropeanEngine,
) -> MakeMCEuropeanEngine raise @base.QlError {
  @base.ql_require(
    self.tolerance is None,
    "chosen random generator policy does not allow an error estimate",
  )
  self.low_discrepancy = true
  self.path_source_policy = None
  self
}

///|
pub fn MakeMCEuropeanEngine::with_pseudo_random(
  self : MakeMCEuropeanEngine,
) -> MakeMCEuropeanEngine {
  self.low_discrepancy = false
  self.path_source_policy = None
  self
}

///|
pub fn MakeMCEuropeanEngine::with_path_source_policy(
  self : MakeMCEuropeanEngine,
  policy : MCPathSourcePolicy[@montecarlo.Path],
) -> MakeMCEuropeanEngine raise @base.QlError {
  @base.ql_require(
    self.tolerance is None || policy.allows_error_estimate,
    "chosen random generator policy does not allow an error estimate",
  )
  self.path_source_policy = Some(policy)
  self
}

///|
pub fn MakeMCEuropeanEngine::operator(
  self : MakeMCEuropeanEngine,
) -> MCEuropeanEngine raise @base.QlError {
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
  @base.ql_require(
    !(self.steps is Some(_) && self.steps_per_year is Some(_)),
    "number of steps overspecified",
  )
  MCEuropeanEngine::new(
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
pub impl @observe.Observable for MCEuropeanEngine with fn node(self) {
  @observe.Observable::node(self.state)
}

///|
pub impl @valuation.AbstractPricingEngine for MCEuropeanEngine with fn reset(
  self,
) {
  @valuation.AbstractPricingEngine::reset(self.state)
}

///|
pub impl @valuation.AbstractPricingEngine for MCEuropeanEngine with fn calculate(
  self,
) raise {
  @valuation.AbstractPricingEngine::calculate(self.state)
}

///|
pub impl MCVanillaEngine for MCEuropeanEngine with fn mc_engine(self) {
  self.state
}

///|
pub impl @instruments.OneAssetOptionEngine for MCEuropeanEngine with fn core(
  self,
) {
  self.state.core
}

///|
pub impl @valuation.AbstractPricingEngine for MCEuropeanEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
