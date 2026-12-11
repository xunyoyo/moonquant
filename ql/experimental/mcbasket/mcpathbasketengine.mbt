// Ported from QuantLib v1.44 ql/experimental/mcbasket/mcpathbasketengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/mcbasket/mcpathbasketengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andrea Odetti

///|
pub type MCPathBasketEnginePathGeneratorType = MultiPathSource

///|
pub type MCPathBasketEnginePathPricerType = MultiPathPrice

///|
pub type MCPathBasketEngineStatsType = @statistics.Statistics

///|
type PathBasketTimeGridFactory = (
  &@processes.StochasticProcess,
  Array[@time.Date],
  Int32,
  Int32,
) -> @lattice.TimeGrid raise

///|
type PathBasketControlPrice = () -> Double raise

///|
type PathBasketControlPricer = () -> MultiPathPrice raise

///|
type PathBasketControlSource = () -> MultiPathSource raise

///|
type PathBasketPricerFactory = (
  &PathPayoff,
  @multi.StochasticProcessArray,
  Array[@time.Date],
  @lattice.TimeGrid,
) -> MultiPathPrice raise

///|
/// Prices a path payoff on the fixing nodes of a simulated multi-asset path.
pub struct EuropeanPathMultiPathPricer {
  priv payoff : &PathPayoff
  priv time_positions : Array[Int32]
  priv forward_term_structures : Array[
    @observe.Handle[&@yield.YieldTermStructure],
  ]
  priv discounts : @linear_algebra.QlArray
}

///|
pub fn EuropeanPathMultiPathPricer::new(
  payoff : &PathPayoff,
  time_positions : Array[Int32],
  forward_term_structures : Array[@observe.Handle[&@yield.YieldTermStructure]],
  discounts : @linear_algebra.QlArray,
) -> Self {
  {
    payoff,
    time_positions: time_positions.copy(),
    forward_term_structures: forward_term_structures.copy(),
    discounts: discounts.copy(),
  }
}

///|
pub fn EuropeanPathMultiPathPricer::operator(
  self : Self,
  multi_path : @montecarlo.MultiPath,
) -> Double raise {
  let number_of_assets = multi_path.asset_number()
  @base.ql_require(
    number_of_assets > 0 && multi_path.path_size() > 0,
    "the path cannot be empty",
  )
  let number_of_times = self.time_positions.length()
  let path = @linear_algebra.Matrix::new(
    number_of_assets,
    number_of_times,
    fill=@base.null(),
  )
  for i in 0..<number_of_times {
    for j in 0..<number_of_assets {
      path.set((j, i), multi_path[j][self.time_positions[i]])
    }
  }
  let values = @linear_algebra.QlArray::new(number_of_times)
  let exercises = @linear_algebra.QlArray::new(0)
  let states : Array[@linear_algebra.QlArray] = []
  self.payoff.value(
    path,
    self.forward_term_structures,
    values,
    exercises,
    states,
  )
  values.dot_product(self.discounts)
}

///|
fn default_path_basket_source(
  process : &@processes.StochasticProcess,
  grid : @lattice.TimeGrid,
  dimension : Int32,
  seed : UInt64,
  bridge : Bool,
) -> MultiPathSource raise {
  make_multi_path_source(
    @montecarlo.MultiVariate::pseudo_random(),
    process,
    grid,
    dimension,
    seed,
    bridge,
  )
}

///|
/// D0336 and D0346 bind this engine to QuantLib's default Statistics type.
pub struct MCPathBasketEngine {
  priv core : @valuation.GenericEngine[
    PathMultiAssetOptionArguments,
    PathMultiAssetOptionResults,
  ]
  priv process : @multi.StochasticProcessArray
  priv time_steps : Int32
  priv time_steps_per_year : Int32
  priv brownian_bridge : Bool
  priv antithetic_variate : Bool
  priv control_variate : Bool
  priv control_variate_enabled : () -> Bool
  priv required_samples : Int32
  priv required_tolerance : Double
  priv max_samples : Int32
  priv seed : UInt64
  priv make_source : PathBasketSourceFactory
  priv make_time_grid : PathBasketTimeGridFactory
  priv make_path_pricer : PathBasketPricerFactory?
  priv new_statistics : () -> @statistics.Statistics
  priv allows_error_estimate : Bool
  priv control_path_pricer : PathBasketControlPricer?
  priv control_path_source : PathBasketControlSource?
  priv control_pricing_engine : &@valuation.AbstractPricingEngine?
  priv control_value : PathBasketControlPrice?
  priv mut current_statistics : @statistics.Statistics?
  priv mut simulation : PathBasketSimulation[@statistics.Statistics]?
}

///|
pub fn MCPathBasketEngine::new(
  process : @multi.StochasticProcessArray,
  time_steps : Int32,
  time_steps_per_year : Int32,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  control_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  control_variate_enabled? : () -> Bool,
  make_source~ : PathBasketSourceFactory = default_path_basket_source,
  make_time_grid~ : PathBasketTimeGridFactory = path_engine_grid,
  make_path_pricer? : PathBasketPricerFactory,
  allows_error_estimate~ : Bool = true,
  control_path_pricer? : PathBasketControlPricer,
  control_path_source? : PathBasketControlSource,
  control_pricing_engine? : &@valuation.AbstractPricingEngine,
  control_value? : PathBasketControlPrice,
) -> Self raise @base.QlError {
  MCPathBasketEngine::new_with_statistics(
    process,
    time_steps,
    time_steps_per_year,
    brownian_bridge,
    antithetic_variate,
    control_variate,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    new_statistics=default_path_statistics,
    control_variate_enabled?,
    make_source~,
    make_time_grid~,
    make_path_pricer?,
    allows_error_estimate~,
    control_path_pricer?,
    control_path_source?,
    control_pricing_engine?,
    control_value?,
  )
}

///|
pub fn MCPathBasketEngine::new_with_statistics(
  process : @multi.StochasticProcessArray,
  time_steps : Int32,
  time_steps_per_year : Int32,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  control_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  new_statistics~ : () -> @statistics.Statistics,
  control_variate_enabled? : () -> Bool,
  make_source~ : PathBasketSourceFactory = default_path_basket_source,
  make_time_grid~ : PathBasketTimeGridFactory = path_engine_grid,
  make_path_pricer? : PathBasketPricerFactory,
  allows_error_estimate~ : Bool = true,
  control_path_pricer? : PathBasketControlPricer,
  control_path_source? : PathBasketControlSource,
  control_pricing_engine? : &@valuation.AbstractPricingEngine,
  control_value? : PathBasketControlPrice,
) -> MCPathBasketEngine raise @base.QlError {
  validate_path_engine_steps(time_steps, time_steps_per_year)
  let core = @valuation.GenericEngine::new(
    PathMultiAssetOptionArguments::new(),
    PathMultiAssetOptionResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @processes.StochasticProcess::node(process),
  )
  {
    core,
    process,
    time_steps,
    time_steps_per_year,
    brownian_bridge,
    antithetic_variate,
    control_variate,
    control_variate_enabled: control_variate_enabled.unwrap_or(() =>
      control_variate),
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    make_source,
    make_time_grid,
    make_path_pricer,
    new_statistics,
    allows_error_estimate,
    current_statistics: None,
    control_path_pricer,
    control_path_source,
    control_pricing_engine,
    control_value,
    simulation: None,
  }
}

///|
/// C++ protected time-grid hook.
pub fn MCPathBasketEngine::time_grid(self : Self) -> @lattice.TimeGrid raise {
  (self.make_time_grid)(
    self.process,
    self.core.get_arguments().fixing_dates,
    self.time_steps,
    self.time_steps_per_year,
  )
}

///|
/// C++ protected path-generator hook.
pub fn MCPathBasketEngine::path_generator(self : Self) -> MultiPathSource raise {
  let (source, _) = self.path_generator_with_grid()
  source
}

///|
fn MCPathBasketEngine::path_generator_with_grid(
  self : Self,
) -> (MultiPathSource, @lattice.TimeGrid) raise {
  @base.ql_require(
    self.core.get_arguments().payoff is Some(_),
    "non-basket payoff given",
  )
  let asset_count = self.process.size()
  let grid = self.time_grid()
  let source = (self.make_source)(
    self.process,
    grid,
    asset_count * (grid.size() - 1),
    self.seed,
    self.brownian_bridge,
  )
  (source, grid)
}

///|
/// C++ protected path-pricer hook.
pub fn MCPathBasketEngine::path_pricer(self : Self) -> MultiPathPrice raise {
  let arguments = self.core.get_arguments()
  guard arguments.payoff is Some(payoff) else {
    @base.ql_fail("non-basket payoff given")
  }
  match self.make_path_pricer {
    Some(factory) =>
      factory(payoff, self.process, arguments.fixing_dates, self.time_grid())
    None => {
      let pricer = self.default_path_pricer(payoff, arguments.fixing_dates)
      path => pricer.operator(path)
    }
  }
}

///|
fn MCPathBasketEngine::default_path_pricer(
  self : Self,
  payoff : &PathPayoff,
  fixing_dates : Array[@time.Date],
) -> EuropeanPathMultiPathPricer raise {
  let process_1d = match
    @equity.as_generalized_black_scholes_process(self.process.process(0)) {
    Some(process) => process
    None => @base.ql_fail("Black-Scholes process required")
  }
  let grid = self.time_grid()
  let times = grid.mandatory_times()
  let number_of_times = times.length()
  @base.ql_require(
    fixing_dates.length() == number_of_times,
    "Invalid dates/times",
  )
  let time_positions : Array[Int32] = []
  let discounts = @linear_algebra.QlArray::new(number_of_times)
  let forwards : Array[@observe.Handle[&@yield.YieldTermStructure]] = []
  let risk_free_rate = process_1d.risk_free_rate()
  for i in 0..<number_of_times {
    time_positions.push(grid.index(times[i]))
    discounts[i] = @yield.YieldTermStructure::discount_time(
      risk_free_rate.get(),
      times[i],
    )
    let implied : &@yield.YieldTermStructure = @yield.ImpliedTermStructure::new(
      risk_free_rate,
      fixing_dates[i],
    )
    let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    handle.link_to(Some(implied))
    forwards.push(handle)
  }
  EuropeanPathMultiPathPricer::new(payoff, time_positions, forwards, discounts)
}

///|
/// Rebuilds the Monte Carlo model using the current pricing arguments.
pub fn MCPathBasketEngine::calculate_mc(
  self : Self,
  required_tolerance : Double,
  required_samples : Int32,
  max_samples : Int32,
) -> Unit raise {
  require_path_simulation_target(required_tolerance, required_samples)
  let use_control_variate = (self.control_variate_enabled)()
  let (control_value, control_pricer, control_source) = if use_control_variate {
    guard self.control_value is Some(make_value) else {
      @base.ql_fail("engine does not provide control-variation price")
    }
    let value = make_value()
    @base.ql_require(
      !@base.is_null(value),
      "engine does not provide control-variation price",
    )
    guard self.control_path_pricer is Some(make_pricer) else {
      @base.ql_fail("engine does not provide control-variation path pricer")
    }
    (
      Some(value),
      Some(make_pricer()),
      self.control_path_source.map(make_source => make_source()),
    )
  } else {
    (None, None, None)
  }
  let (source, grid) = self.path_generator_with_grid()
  let pricer = self.path_pricer()
  let statistics = (self.new_statistics)()
  self.current_statistics = Some(statistics)
  let simulation = new_path_engine_simulation(
    self.antithetic_variate,
    use_control_variate,
    path_source=source,
    path_pricer=pricer,
    time_grid=grid,
    statistics,
    control_path_pricer?=control_pricer,
    control_path_source?=control_source,
    control_pricing_engine?=self.control_pricing_engine,
    control_value?,
  )
  self.simulation = Some(simulation)
  simulation.calculate(required_tolerance, required_samples, max_samples)
}

///|
fn MCPathBasketEngine::active_simulation(
  self : Self,
) -> PathBasketSimulation[@statistics.Statistics] raise @base.QlError {
  guard self.simulation is Some(simulation) else {
    @base.ql_fail("simulation not initialized")
  }
  simulation
}

///|
pub fn MCPathBasketEngine::calculate(self : Self) -> Unit raise {
  self.calculate_mc(
    self.required_tolerance,
    self.required_samples,
    self.max_samples,
  )
  store_path_engine_results(
    self.core.get_results().instrument_results,
    self.active_simulation(),
    self.allows_error_estimate,
  )
}

///|
pub fn MCPathBasketEngine::value(
  self : Self,
  tolerance : Double,
  max_samples? : Int32,
  min_samples? : Int32,
) -> Double raise {
  self.active_simulation().value(tolerance, max_samples?, min_samples?)
}

///|
pub fn MCPathBasketEngine::value_with_samples(
  self : Self,
  samples : Int32,
) -> Double raise {
  self.active_simulation().valueWithSamples(samples)
}

///|
pub fn MCPathBasketEngine::error_estimate(self : Self) -> Double raise {
  self.active_simulation().errorEstimate()
}

///|
pub fn MCPathBasketEngine::sample_accumulator(
  self : Self,
) -> @statistics.Statistics raise {
  let statistics = match self.current_statistics {
    Some(statistics) => statistics
    None => self.active_simulation().sampleAccumulator()
  }
  copy_path_statistics(statistics)
}

///|
pub impl @observe.Observable for MCPathBasketEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for MCPathBasketEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for MCPathBasketEngine with fn calculate(
  self,
) raise {
  MCPathBasketEngine::calculate(self)
}

///|
pub impl PathMultiAssetOptionEngine for MCPathBasketEngine with fn core(self) {
  self.core
}

///|
pub struct MakeMCPathBasketEngine {
  priv process : @multi.StochasticProcessArray
  priv mut steps : Int32
  priv mut steps_per_year : Int32
  priv mut brownian_bridge : Bool
  priv mut antithetic : Bool
  priv mut control_variate : Bool
  priv mut samples : Int32
  priv mut tolerance : Double
  priv mut max_samples : Int32
  priv mut seed : UInt64
  priv make_source : PathBasketSourceFactory
  priv new_statistics : () -> @statistics.Statistics
  priv allows_error_estimate : Bool
}

///|
pub fn MakeMCPathBasketEngine::new(
  process : @multi.StochasticProcessArray,
  make_source~ : PathBasketSourceFactory = default_path_basket_source,
  new_statistics~ : () -> @statistics.Statistics = default_path_statistics,
  allows_error_estimate~ : Bool = true,
) -> Self {
  {
    process,
    steps: @base.null(),
    steps_per_year: @base.null(),
    brownian_bridge: false,
    antithetic: false,
    control_variate: false,
    samples: @base.null(),
    tolerance: @base.null(),
    max_samples: @base.null(),
    seed: 0,
    make_source,
    new_statistics,
    allows_error_estimate,
  }
}

///|
pub fn MakeMCPathBasketEngine::withSteps(self : Self, steps : Int32) -> Self {
  self.steps = steps
  self
}

///|
pub fn MakeMCPathBasketEngine::withStepsPerYear(
  self : Self,
  steps : Int32,
) -> Self {
  self.steps_per_year = steps
  self
}

///|
pub fn MakeMCPathBasketEngine::withBrownianBridge(
  self : Self,
  enabled~ : Bool = true,
) -> Self {
  self.brownian_bridge = enabled
  self
}

///|
pub fn MakeMCPathBasketEngine::withAntitheticVariate(
  self : Self,
  enabled~ : Bool = true,
) -> Self {
  self.antithetic = enabled
  self
}

///|
pub fn MakeMCPathBasketEngine::withControlVariate(
  self : Self,
  enabled~ : Bool = true,
) -> Self {
  self.control_variate = enabled
  self
}

///|
pub fn MakeMCPathBasketEngine::withSamples(
  self : Self,
  samples : Int32,
) -> Self raise @base.QlError {
  @base.ql_require(@base.is_null(self.tolerance), "tolerance already set")
  self.samples = samples
  self
}

///|
pub fn MakeMCPathBasketEngine::withAbsoluteTolerance(
  self : Self,
  tolerance : Double,
) -> Self raise @base.QlError {
  @base.ql_require(@base.is_null(self.samples), "number of samples already set")
  @base.ql_require(
    self.allows_error_estimate,
    "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = tolerance
  self
}

///|
pub fn MakeMCPathBasketEngine::withMaxSamples(
  self : Self,
  samples : Int32,
) -> Self {
  self.max_samples = samples
  self
}

///|
pub fn MakeMCPathBasketEngine::withSeed(self : Self, seed : UInt64) -> Self {
  self.seed = seed
  self
}

///|
pub fn MakeMCPathBasketEngine::operator(
  self : Self,
) -> MCPathBasketEngine raise @base.QlError {
  MCPathBasketEngine::new_with_statistics(
    self.process,
    self.steps,
    self.steps_per_year,
    self.brownian_bridge,
    self.antithetic,
    self.control_variate,
    self.samples,
    self.tolerance,
    self.max_samples,
    self.seed,
    make_source=self.make_source,
    new_statistics=self.new_statistics,
    allows_error_estimate=self.allows_error_estimate,
  )
}
