// Ported from QuantLib v1.44 ql/pricingengines/vanilla/mcvanillaengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2003, 2004, 2005, 2007 StatPro Italia srl

///|
/// Shared configuration for Monte Carlo vanilla engine implementations.
pub struct MCVanillaEngineBase {
  priv process : &@processes.StochasticProcess
  priv time_steps : Int32
  priv time_steps_per_year : Int32
  priv required_samples : Int32
  priv max_samples : Int32
  priv required_tolerance : Double
  priv brownian_bridge : Bool
  priv seed : UInt64
  priv antithetic_variate : Bool
  priv control_variate : Bool
}

///|
/// Creates shared state for a Monte Carlo vanilla engine.
pub fn MCVanillaEngineBase::new(
  process : &@processes.StochasticProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  control_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
) -> MCVanillaEngineBase raise @base.QlError {
  @base.ql_require(
    !@base.is_null(time_steps) || !@base.is_null(time_steps_per_year),
    "no time steps provided",
  )
  @base.ql_require(
    @base.is_null(time_steps) || @base.is_null(time_steps_per_year),
    "both time steps and time steps per year were provided",
  )
  @base.ql_require(
    time_steps != 0,
    "timeSteps must be positive, " + time_steps.to_string() + " not allowed",
  )
  @base.ql_require(
    time_steps_per_year != 0,
    "timeStepsPerYear must be positive, " +
    time_steps_per_year.to_string() +
    " not allowed",
  )
  {
    process,
    time_steps,
    time_steps_per_year,
    required_samples,
    max_samples,
    required_tolerance,
    brownian_bridge,
    seed,
    antithetic_variate,
    control_variate,
  }
}

///|
/// Open interface for concrete Monte Carlo vanilla option pricing engines.
/// Compose with the instrument's engine trait and return the shared state
/// from `mc_engine`. Implement `AbstractPricingEngine::calculate` by delegating
/// to `MCVanillaEngine::calculate_mc` (K0055).
pub(open) trait MCVanillaEngine: @valuation.AbstractPricingEngine {
  fn mc_engine(Self) -> &@valuation.AbstractPricingEngine
  fn calculate_mc(Self) -> Unit raise = _
}

///|
impl MCVanillaEngine with fn calculate_mc(self) raise {
  @valuation.AbstractPricingEngine::calculate(self.mc_engine())
}

///|
/// Typed hooks for the C++ path, RNG, statistics and control-variation
/// policies. A state with new option arguments invokes the hooks afresh.
pub(all) struct MCVanillaEngineHooks[PathType, Arguments, Statistics] {
  get_exercise : (Arguments) -> &@valuation.Exercise raise
  time_grid : ((Arguments) -> @lattice.TimeGrid raise)?
  make_path_source : (
    Int32,
    UInt64,
    &@processes.StochasticProcess,
    @lattice.TimeGrid,
    Bool,
  ) -> @montecarlo.McPathSource[PathType] raise
  path_source : ((Arguments) -> @montecarlo.McPathSource[PathType] raise)?
  path_pricer : (Arguments) -> ((PathType) -> Double raise) raise
  new_statistics : () -> Statistics
  samples : (Statistics) -> Int32
  mean : (Statistics) -> Double raise
  error_estimate : (Statistics) -> Double raise
  accumulate : (Statistics, Double, Double) -> Unit raise
  allows_error_estimate : Bool
  control_pricing_engine : ((Arguments) -> &@valuation.AbstractPricingEngine?)?
  control_value : ((Arguments) -> Double raise)?
  control_path_pricer : ((Arguments) -> ((PathType) -> Double raise) raise)?
  control_path_source : ((Arguments) -> @montecarlo.McPathSource[PathType] raise)?
}

///|
/// Shared engine state with the concrete instrument's argument and result types.
/// The typed callbacks represent protected virtual hooks (K0058).
pub struct MCVanillaEngineState[PathType, Arguments, Results, Statistics] {
  configuration : MCVanillaEngineBase
  core : @valuation.GenericEngine[Arguments, Results]
  priv hooks : MCVanillaEngineHooks[PathType, Arguments, Statistics]
  priv mut simulation : @framework.McSimulationBase[
    PathType,
    Double,
    Statistics,
  ]?
  priv control_core : ((Arguments, &@valuation.AbstractPricingEngine) -> @valuation.GenericEngine[
    Arguments,
    Results,
  ]?)?
}

///|
/// Registers the engine core with the stochastic process. Specialized
/// instruments can supply a typed control core. Its hook copies the current
/// arguments into the control core and returns None for an incompatible engine.
pub fn[PathType, Arguments, Results, Statistics] MCVanillaEngineState::new(
  configuration : MCVanillaEngineBase,
  core : @valuation.GenericEngine[Arguments, Results],
  hooks : MCVanillaEngineHooks[PathType, Arguments, Statistics],
  control_core? : (Arguments, &@valuation.AbstractPricingEngine) -> @valuation.GenericEngine[
    Arguments,
    Results,
  ]?,
) -> MCVanillaEngineState[PathType, Arguments, Results, Statistics] raise @base.QlError {
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(configuration.process),
  )
  { configuration, core, hooks, control_core, simulation: None, }
}

///|
/// Constructs the default C++ VanillaOption specialization. If the derived
/// engine supplies a control pricing engine, the shared calculation copies
/// the current OptionArguments into it and calls its pricing routine.
pub fn[PathType, Statistics] MCVanillaEngineState::for_vanilla_option(
  configuration : MCVanillaEngineBase,
  core : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ],
  hooks : MCVanillaEngineHooks[PathType, @valuation.OptionArguments, Statistics],
) -> MCVanillaEngineState[
  PathType,
  @valuation.OptionArguments,
  @instruments.OneAssetOptionResults,
  Statistics,
] raise @base.QlError {
  MCVanillaEngineState::new(
    configuration,
    core,
    hooks,
    control_core=vanilla_control_core,
  )
}

///|
/// C++ protected `controlVariateValue()` implementation for derived engines.
/// Pass the current option arguments and the simulation's control pricing engine.
pub fn MCVanillaEngineBase::control_variate_value(
  arguments : @valuation.OptionArguments,
  control_pe : &@valuation.AbstractPricingEngine?,
) -> Double raise {
  price_control_engine(arguments, control_pe, Some(vanilla_control_core))
}

///|
fn vanilla_control_core(
  arguments : @valuation.OptionArguments,
  control_pe : &@valuation.AbstractPricingEngine,
) -> @valuation.GenericEngine[
  @valuation.OptionArguments,
  @instruments.OneAssetOptionResults,
]? {
  // D0211 / K0056 maps both Inst::arguments and Inst::results dynamic_casts
  // to as_one_asset_option_engine. Typed core() makes an inconsistent result
  // type unreachable.
  guard @instruments.as_one_asset_option_engine(control_pe) is Some(engine) else {
    return None
  }
  let core = engine.core()
  let control_arguments = core.get_arguments()
  control_arguments.set_payoff(arguments.payoff)
  control_arguments.set_exercise(arguments.exercise)
  Some(core)
}

///|
fn[Arguments, Results : @valuation.InstrumentEngineResults] price_control_engine(
  arguments : Arguments,
  control_engine : &@valuation.AbstractPricingEngine?,
  control_core : ((Arguments, &@valuation.AbstractPricingEngine) -> @valuation.GenericEngine[
    Arguments,
    Results,
  ]?)?,
) -> Double raise {
  @base.ql_require(
    control_engine is Some(_),
    "engine does not provide control variation pricing engine",
  )
  let control_pe = control_engine.unwrap()
  let core = control_core.bind(get_core => get_core(arguments, control_pe))
  @base.ql_require(core is Some(_), "engine is using inconsistent arguments")
  @valuation.AbstractPricingEngine::calculate(control_pe)
  let results = @valuation.InstrumentEngineResults::instrument_results(
    core.unwrap().get_results(),
  )
  results.value.unwrap_or(@base.null())
}

///|
/// C++ protected `timeGrid()` implementation shared by engine subclasses.
pub fn MCVanillaEngineBase::time_grid(
  self : MCVanillaEngineBase,
  exercise : &@valuation.Exercise,
) -> @lattice.TimeGrid raise @base.QlError {
  let expiry = exercise.last_date()
  let t = @processes.StochasticProcess::time(self.process, expiry)
  if !@base.is_null(self.time_steps) {
    @lattice.TimeGrid::new(t, self.time_steps)
  } else if !@base.is_null(self.time_steps_per_year) {
    let steps = (self.time_steps_per_year.to_double() * t).to_int()
    @lattice.TimeGrid::new(t, @cmp.maximum(steps, 1))
  } else {
    @base.ql_fail("time steps not specified")
  }
}

///|
/// C++ protected `pathGenerator()` implementation using the engine RNG hook.
pub fn[PathType] MCVanillaEngineBase::path_generator(
  self : MCVanillaEngineBase,
  grid : @lattice.TimeGrid,
  make_path_source : (
    Int32,
    UInt64,
    &@processes.StochasticProcess,
    @lattice.TimeGrid,
    Bool,
  ) -> @montecarlo.McPathSource[PathType] raise,
) -> @montecarlo.McPathSource[PathType] raise {
  let dimensions = self.process.factors() * (grid.size() - 1)
  make_path_source(
    dimensions,
    self.seed,
    self.process,
    grid,
    self.brownian_bridge,
  )
}

///|
/// C++ protected `timeGrid()` hook with the regular-grid default.
pub fn[PathType, Arguments, Results, Statistics] MCVanillaEngineState::time_grid(
  self : MCVanillaEngineState[PathType, Arguments, Results, Statistics],
) -> @lattice.TimeGrid raise {
  let arguments = self.core.get_arguments()
  match self.hooks.time_grid {
    Some(time_grid) => time_grid(arguments)
    None => self.configuration.time_grid((self.hooks.get_exercise)(arguments))
  }
}

///|
/// C++ protected `pathGenerator()` hook. The default dispatches through
/// the effective time grid before building the random sequence.
pub fn[PathType, Arguments, Results, Statistics] MCVanillaEngineState::path_generator(
  self : MCVanillaEngineState[PathType, Arguments, Results, Statistics],
) -> @montecarlo.McPathSource[PathType] raise {
  let (source, _) = self.path_source_and_grid()
  source
}

///|
fn[PathType, Arguments, Results, Statistics] MCVanillaEngineState::path_source_and_grid(
  self : MCVanillaEngineState[PathType, Arguments, Results, Statistics],
) -> (@montecarlo.McPathSource[PathType], @lattice.TimeGrid?) raise {
  match self.hooks.path_source {
    Some(path_source) => (path_source(self.core.get_arguments()), None)
    None => {
      let grid = self.time_grid()
      let source = self.configuration.path_generator(
        grid,
        self.hooks.make_path_source,
      )
      (source, Some(grid))
    }
  }
}

///|
/// C++ protected `pathPricer()` hook evaluated with the current arguments.
pub fn[PathType, Arguments, Results, Statistics] MCVanillaEngineState::path_pricer(
  self : MCVanillaEngineState[PathType, Arguments, Results, Statistics],
) -> ((PathType) -> Double raise) raise {
  (self.hooks.path_pricer)(self.core.get_arguments())
}

///|
/// C++ protected `controlVariateValue()` hook and its instrument-family default.
pub fn[
  PathType,
  Arguments,
  Results : @valuation.InstrumentEngineResults,
  Statistics,
] MCVanillaEngineState::control_variate_value(
  self : MCVanillaEngineState[PathType, Arguments, Results, Statistics],
) -> Double raise {
  let arguments = self.core.get_arguments()
  if self.hooks.control_value is Some(control_value) {
    return control_value(arguments)
  }
  let engine = match self.hooks.control_pricing_engine {
    Some(hook) => hook(arguments)
    None => None
  }
  price_control_engine(arguments, engine, self.control_core)
}

///|
/// Initializes the Monte Carlo model with the requested sampling settings.
pub fn[
  PathType,
  Arguments,
  Results : @valuation.InstrumentEngineResults,
  Statistics,
] MCVanillaEngineState::calculate(
  self : MCVanillaEngineState[PathType, Arguments, Results, Statistics],
  tolerance : Double,
  samples : Int32,
  max_samples : Int32,
) -> Unit raise {
  let configuration = self.configuration
  let hooks = self.hooks
  // Check sampling inputs before pricing the optional control, as in McSimulation.
  @base.ql_require(
    !@base.is_null(tolerance) || !@base.is_null(samples),
    "neither tolerance nor number of samples set",
  )
  let (control_value, control_path_pricer, control_path_source) : (
    Double?,
    (() -> (PathType) -> Double raise)?,
    (() -> @montecarlo.McPathSource[PathType] raise)?,
  ) = if configuration.control_variate {
    let value = self.control_variate_value()
    @base.ql_require(
      !@base.is_null(value),
      "engine does not provide control-variation price",
    )
    @base.ql_require(
      hooks.control_path_pricer is Some(_),
      "engine does not provide control-variation path pricer",
    )
    let arguments = self.core.get_arguments()
    let pricer = hooks.control_path_pricer.unwrap()(arguments)
    let source = hooks.control_path_source.map(hook => hook(arguments))
    let control_source = source.map(fn(source) {
      let generate : () -> @montecarlo.McPathSource[PathType] raise = () =>
        source
      generate
    })
    (Some(value), Some(() => pricer), control_source)
  } else {
    (None, None, None)
  }
  let (path_source, grid) = self.path_source_and_grid()
  let path_pricer = self.path_pricer()
  let simulation = @framework.McSimulationBase::new(
    configuration.antithetic_variate,
    configuration.control_variate,
    path_source=() => path_source,
    path_pricer=() => path_pricer,
    // McSimulationBase takes an infallible grid callback. A custom path source
    // owns its grid and may bypass the engine's grid hook entirely.
    time_grid=() => grid.unwrap_or(@lattice.TimeGrid::default()),
    new_statistics=hooks.new_statistics,
    samples=hooks.samples,
    mean=hooks.mean,
    error_estimate=hooks.error_estimate,
    max_error=error => error,
    accumulate=hooks.accumulate,
    control_value?,
    control_path_pricer?,
    control_path_source?,
  )
  // QuantLib installs the model before sampling, so samples already collected
  // remain available if convergence or path pricing raises.
  self.simulation = Some(simulation)
  simulation.calculate(tolerance, samples, max_samples)
}

///|
fn[PathType, Arguments, Results, Statistics] MCVanillaEngineState::current_simulation(
  self : MCVanillaEngineState[PathType, Arguments, Results, Statistics],
) -> @framework.McSimulationBase[PathType, Double, Statistics] raise @base.QlError {
  match self.simulation {
    Some(simulation) => simulation
    None => @base.ql_fail("Monte Carlo model has not been initialized")
  }
}

///|
/// Continues sampling the current model until the absolute tolerance is met.
pub fn[PathType, Arguments, Results, Statistics] MCVanillaEngineState::value(
  self : MCVanillaEngineState[PathType, Arguments, Results, Statistics],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
  min_samples~ : Int32 = 1023,
) -> Double raise {
  self.current_simulation().value(tolerance, max_samples~, min_samples~)
}

///|
/// Extends the current simulation to the requested total sample count.
pub fn[PathType, Arguments, Results, Statistics] MCVanillaEngineState::value_with_samples(
  self : MCVanillaEngineState[PathType, Arguments, Results, Statistics],
  samples : Int32,
) -> Double raise {
  self.current_simulation().valueWithSamples(samples)
}

///|
/// Computes the error estimate from the current sample accumulator.
pub fn[PathType, Arguments, Results, Statistics] MCVanillaEngineState::error_estimate(
  self : MCVanillaEngineState[PathType, Arguments, Results, Statistics],
) -> Double raise {
  self.current_simulation().errorEstimate()
}

///|
/// Returns the statistics for the current Monte Carlo model.
pub fn[PathType, Arguments, Results, Statistics] MCVanillaEngineState::sample_accumulator(
  self : MCVanillaEngineState[PathType, Arguments, Results, Statistics],
) -> Statistics raise {
  self.current_simulation().sampleAccumulator()
}

///|
fn[
  PathType,
  Arguments,
  Results : @valuation.InstrumentEngineResults,
  Statistics,
] MCVanillaEngineState::calculate_price(
  self : MCVanillaEngineState[PathType, Arguments, Results, Statistics],
) -> Unit raise {
  let configuration = self.configuration
  self.calculate(
    configuration.required_tolerance,
    configuration.required_samples,
    configuration.max_samples,
  )
  let results = @valuation.InstrumentEngineResults::instrument_results(
    self.core.get_results(),
  )
  let value = (self.hooks.mean)(self.sample_accumulator())
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
  if self.hooks.allows_error_estimate {
    results.set_values(
      value~,
      error_estimate=self.error_estimate(),
      valuation_date?=results.valuation_date,
    )
  }
}

///|
pub impl[PathType, Arguments, Results, Statistics] @observe.Observable for MCVanillaEngineState[
  PathType,
  Arguments,
  Results,
  Statistics,
] with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl[
  PathType,
  Arguments,
  Results : @valuation.PricingEngineResults + @valuation.InstrumentEngineResults,
  Statistics,
] @valuation.AbstractPricingEngine for MCVanillaEngineState[
  PathType,
  Arguments,
  Results,
  Statistics,
] with fn reset(self) {
  self.core.reset()
}

///|
pub impl[
  PathType,
  Arguments,
  Results : @valuation.PricingEngineResults + @valuation.InstrumentEngineResults,
  Statistics,
] @valuation.AbstractPricingEngine for MCVanillaEngineState[
  PathType,
  Arguments,
  Results,
  Statistics,
] with fn calculate(self) raise {
  self.calculate_price()
}

///|
pub impl[
  PathType,
  Arguments,
  Results : @valuation.PricingEngineResults + @valuation.InstrumentEngineResults,
  Statistics,
] MCVanillaEngine for MCVanillaEngineState[
  PathType,
  Arguments,
  Results,
  Statistics,
] with fn mc_engine(self) {
  self
}

///|
/// Returns the process used by the engine.
pub fn MCVanillaEngineBase::process(
  self : MCVanillaEngineBase,
) -> &@processes.StochasticProcess {
  self.process
}

///|
/// Returns the configured regular time-step count, or Null when unspecified.
pub fn MCVanillaEngineBase::time_steps(self : MCVanillaEngineBase) -> Int32 {
  self.time_steps
}

///|
/// Returns the configured time steps per year, or Null when unspecified.
pub fn MCVanillaEngineBase::time_steps_per_year(
  self : MCVanillaEngineBase,
) -> Int32 {
  self.time_steps_per_year
}

///|
/// Returns the configured number of samples, or Null when unspecified.
pub fn MCVanillaEngineBase::required_samples(
  self : MCVanillaEngineBase,
) -> Int32 {
  self.required_samples
}

///|
/// Returns the configured maximum number of samples, or Null when unspecified.
pub fn MCVanillaEngineBase::max_samples(self : MCVanillaEngineBase) -> Int32 {
  self.max_samples
}

///|
/// Returns the configured absolute tolerance, or Null when unspecified.
pub fn MCVanillaEngineBase::required_tolerance(
  self : MCVanillaEngineBase,
) -> Double {
  self.required_tolerance
}

///|
/// Returns whether Brownian-bridge path generation is enabled.
pub fn MCVanillaEngineBase::brownian_bridge(self : MCVanillaEngineBase) -> Bool {
  self.brownian_bridge
}

///|
/// Returns the sequence generator seed.
pub fn MCVanillaEngineBase::seed(self : MCVanillaEngineBase) -> UInt64 {
  self.seed
}

///|
/// Returns whether antithetic variates are enabled.
pub fn MCVanillaEngineBase::antithetic_variate(
  self : MCVanillaEngineBase,
) -> Bool {
  self.antithetic_variate
}

///|
/// Returns whether control variates are enabled.
pub fn MCVanillaEngineBase::control_variate(self : MCVanillaEngineBase) -> Bool {
  self.control_variate
}
