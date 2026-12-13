// Ported from QuantLib v1.44 ql/pricingengines/barrier/mcbarrierengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/barrier/mcbarrierengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Neil Firth
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2003, 2004, 2005 StatPro Italia srl

///|
/// Path pricer with Brownian-bridge barrier crossing correction.
pub struct BarrierPathPricer {
  priv barrier_type : @instruments.Barrier
  priv barrier : Double
  priv rebate : Double
  priv process : &@processes.StochasticProcess1D
  priv sequence_gen : @randomnumbers.RandomSequenceGenerator[
    @randomnumbers.MersenneTwisterUniformRng,
  ]
  priv payoff : @instruments.PlainVanillaPayoff
  priv discounts : Array[Double]
}

///|
pub fn BarrierPathPricer::new(
  barrier_type : @instruments.Barrier,
  barrier : Double,
  rebate : Double,
  option_type : @valuation.OptionType,
  strike : Double,
  discounts : Array[Double],
  process : &@processes.StochasticProcess1D,
  sequence_gen : @randomnumbers.RandomSequenceGenerator[
    @randomnumbers.MersenneTwisterUniformRng,
  ],
) -> Self raise @base.QlError {
  @base.ql_require(strike >= 0.0, "strike less than zero not allowed")
  @base.ql_require(barrier > 0.0, "barrier less/equal zero not allowed")
  {
    barrier_type,
    barrier,
    rebate,
    process,
    sequence_gen,
    payoff: @instruments.PlainVanillaPayoff::new(option_type, strike),
    discounts,
  }
}

///|
pub fn BarrierPathPricer::operator(
  self : Self,
  path : @montecarlo.Path,
) -> Double raise @base.QlError {
  let n = path.length()
  @base.ql_require(n > 1, "the path cannot be empty")
  let uniforms = self.sequence_gen.next_sequence().value
  let mut is_option_active = match self.barrier_type {
    @instruments.DownIn | @instruments.UpIn => false
    @instruments.DownOut | @instruments.UpOut => true
  }
  let mut knock_node = -1
  let mut asset_price = path.front()
  let time_grid = path.time_grid()
  for i = 0; i < n - 1; i = i + 1 {
    let new_asset_price = path[i + 1]
    let vol = self.process.diffusion(time_grid[i], asset_price)
    let dt = time_grid.dt(i)
    let x = @math.ln(new_asset_price / asset_price)
    let y = match self.barrier_type {
      @instruments.DownIn | @instruments.DownOut =>
        0.5 *
        (x - (x * x - 2.0 * vol * vol * dt * @math.ln(uniforms[i])).sqrt())
      @instruments.UpIn | @instruments.UpOut =>
        0.5 *
        (
          x +
          (x * x - 2.0 * vol * vol * dt * @math.ln(1.0 - uniforms[i])).sqrt()
        )
    }
    let extremum = asset_price * @math.exp(y)
    match self.barrier_type {
      @instruments.DownIn if extremum <= self.barrier => {
        is_option_active = true
        if knock_node < 0 {
          knock_node = i + 1
        }
      }
      @instruments.UpIn if extremum >= self.barrier => {
        is_option_active = true
        if knock_node < 0 {
          knock_node = i + 1
        }
      }
      @instruments.DownOut if extremum <= self.barrier => {
        is_option_active = false
        if knock_node < 0 {
          knock_node = i + 1
        }
      }
      @instruments.UpOut if extremum >= self.barrier => {
        is_option_active = false
        if knock_node < 0 {
          knock_node = i + 1
        }
      }
      _ => ()
    }
    asset_price = new_asset_price
  }
  if is_option_active {
    @base.ql_wrap(() => @valuation.Payoff::evaluate(self.payoff, asset_price)) *
    self.discounts[self.discounts.length() - 1]
  } else {
    match self.barrier_type {
      @instruments.DownIn | @instruments.UpIn =>
        self.rebate * self.discounts[self.discounts.length() - 1]
      @instruments.DownOut | @instruments.UpOut =>
        self.rebate * self.discounts[knock_node]
    }
  }
}

///|
/// Path pricer using discrete monitoring at the supplied path nodes.
pub struct BiasedBarrierPathPricer {
  priv barrier_type : @instruments.Barrier
  priv barrier : Double
  priv rebate : Double
  priv payoff : @instruments.PlainVanillaPayoff
  priv discounts : Array[Double]
}

///|
pub fn BiasedBarrierPathPricer::new(
  barrier_type : @instruments.Barrier,
  barrier : Double,
  rebate : Double,
  option_type : @valuation.OptionType,
  strike : Double,
  discounts : Array[Double],
) -> Self raise @base.QlError {
  @base.ql_require(strike >= 0.0, "strike less than zero not allowed")
  @base.ql_require(barrier > 0.0, "barrier less/equal zero not allowed")
  {
    barrier_type,
    barrier,
    rebate,
    payoff: @instruments.PlainVanillaPayoff::new(option_type, strike),
    discounts,
  }
}

///|
pub fn BiasedBarrierPathPricer::operator(
  self : Self,
  path : @montecarlo.Path,
) -> Double raise @base.QlError {
  let n = path.length()
  @base.ql_require(n > 1, "the path cannot be empty")
  let mut is_option_active = match self.barrier_type {
    @instruments.DownIn | @instruments.UpIn => false
    @instruments.DownOut | @instruments.UpOut => true
  }
  let mut knock_node = -1
  let mut asset_price = path.front()
  for i in 1..<n {
    asset_price = path[i]
    match self.barrier_type {
      @instruments.DownIn if asset_price <= self.barrier => {
        is_option_active = true
        if knock_node < 0 {
          knock_node = i
        }
      }
      @instruments.UpIn if asset_price >= self.barrier => {
        is_option_active = true
        if knock_node < 0 {
          knock_node = i
        }
      }
      @instruments.DownOut if asset_price <= self.barrier => {
        is_option_active = false
        if knock_node < 0 {
          knock_node = i
        }
      }
      @instruments.UpOut if asset_price >= self.barrier => {
        is_option_active = false
        if knock_node < 0 {
          knock_node = i
        }
      }
      _ => ()
    }
  }
  if is_option_active {
    @base.ql_wrap(() => @valuation.Payoff::evaluate(self.payoff, asset_price)) *
    self.discounts[self.discounts.length() - 1]
  } else {
    match self.barrier_type {
      @instruments.DownIn | @instruments.UpIn =>
        self.rebate * self.discounts[self.discounts.length() - 1]
      @instruments.DownOut | @instruments.UpOut =>
        self.rebate * self.discounts[knock_node]
    }
  }
}

///|
/// Monte Carlo engine for barrier options with pseudo-random or low-discrepancy paths.
pub struct MCBarrierEngine {
  core : @valuation.GenericEngine[
    @options.BarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  process : @equity.GeneralizedBlackScholesProcess
  time_steps : Int32
  time_steps_per_year : Int32
  brownian_bridge : Bool
  antithetic_variate : Bool
  required_samples : Int32
  required_tolerance : Double
  max_samples : Int32
  biased : Bool
  seed : UInt64
  low_discrepancy : Bool
  mut simulation : @framework.McSimulationBase[
    @montecarlo.Path,
    Double,
    @statistics.GeneralStatistics,
  ]?
}

///|
pub fn MCBarrierEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  biased : Bool,
  seed : UInt64,
  low_discrepancy~ : Bool = false,
) -> Self raise @base.QlError {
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
  let core = @valuation.GenericEngine::new(
    @options.BarrierOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Node::register_with(
    @observe.Observable::node(core),
    @observe.Observable::node(process),
  )
  {
    core,
    process,
    time_steps,
    time_steps_per_year,
    brownian_bridge,
    antithetic_variate,
    required_samples,
    required_tolerance,
    max_samples,
    biased,
    seed,
    low_discrepancy,
    simulation: None,
  }
}

///|
fn MCBarrierEngine::current_simulation(
  self : Self,
) -> @framework.McSimulationBase[
  @montecarlo.Path,
  Double,
  @statistics.GeneralStatistics,
] raise @base.QlError {
  match self.simulation {
    Some(simulation) => simulation
    None => @base.ql_fail("Monte Carlo model has not been initialized")
  }
}

///|
/// Continues sampling until the absolute error meets the requested tolerance.
pub fn MCBarrierEngine::value(
  self : Self,
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
  min_samples~ : Int32 = 1023,
) -> Double raise {
  self.current_simulation().value(tolerance, max_samples~, min_samples~)
}

///|
/// Extends the simulation to the requested total number of samples.
pub fn MCBarrierEngine::value_with_samples(
  self : Self,
  samples : Int32,
) -> Double raise {
  self.current_simulation().valueWithSamples(samples)
}

///|
/// Returns the error estimate from the retained simulation.
pub fn MCBarrierEngine::error_estimate(self : Self) -> Double raise {
  self.current_simulation().errorEstimate()
}

///|
/// Returns the statistics accumulated by the retained simulation.
pub fn MCBarrierEngine::sample_accumulator(
  self : Self,
) -> @statistics.GeneralStatistics raise {
  self.current_simulation().sampleAccumulator()
}

///|
pub fn MCBarrierEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.core.get_arguments()
  let results = self.core.get_results()
  @valuation.PricingEngineResults::reset(results)
  @valuation.PricingEngineArguments::validate(arguments)
  let spot = @processes.StochasticProcess1D::x0(self.process)
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let barrier = arguments.barrier.unwrap()
  let barrier_type = arguments.barrier_type.unwrap()
  let triggered = match barrier_type {
    @instruments.DownIn | @instruments.DownOut => spot <= barrier
    @instruments.UpIn | @instruments.UpOut => spot >= barrier
  }
  @base.ql_require(!triggered, "barrier touched")
  let exercise = arguments.exercise.unwrap()
  let residual_time = @processes.StochasticProcess1D::time(
    self.process,
    exercise.last_date(),
  )
  let steps = if !@base.is_null(self.time_steps) {
    self.time_steps
  } else {
    let annual_steps = (self.time_steps_per_year.to_double() * residual_time).to_int()
    if annual_steps > 1 {
      annual_steps
    } else {
      1
    }
  }
  let grid = @lattice.TimeGrid::new(residual_time, steps)
  let process_1d : &@processes.StochasticProcess1D = self.process
  let process_view = process_1d.stochastic_process_1d_as_process()
  let source = if self.low_discrepancy {
    @montecarlo.McPathSource::from_path_generator(
      @montecarlo.PathGenerator::with_time_grid(
        process_view,
        grid,
        @randomnumbers.low_discrepancy().make_sequence_generator(
          grid.size() - 1,
          seed=self.seed,
        ),
        self.brownian_bridge,
      ),
    )
  } else {
    @montecarlo.McPathSource::from_path_generator(
      @montecarlo.PathGenerator::with_time_grid(
        process_view,
        grid,
        @randomnumbers.pseudo_random().make_sequence_generator(
          grid.size() - 1,
          seed=self.seed,
        ),
        self.brownian_bridge,
      ),
    )
  }
  let payoff = match
    @instruments.as_striked_type_payoff(arguments.payoff.unwrap()) {
    Some(payoff) => payoff
    None => @base.ql_fail("non-plain payoff given")
  }
  @base.ql_require(
    @instruments.StrikedTypePayoff::payoff_kind(payoff) ==
    @instruments.PlainVanilla,
    "non-plain payoff given",
  )
  let option_type = @instruments.TypePayoff::option_type(payoff)
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let discount_curve = self.process.risk_free_rate().get()
  let discounts = Array::make(grid.size(), 0.0)
  for i in 0..<grid.size() {
    discounts[i] = discount_curve.discount_time(grid[i])
  }
  let biased_pricer = if self.biased {
    Some(
      BiasedBarrierPathPricer::new(
        barrier_type,
        barrier,
        arguments.rebate.unwrap(),
        option_type,
        strike,
        discounts,
      ),
    )
  } else {
    None
  }
  let bridge_pricer = if self.biased {
    None
  } else {
    let uniforms = @randomnumbers.RandomSequenceGenerator::new(
      grid.size() - 1,
      @randomnumbers.MersenneTwisterUniformRng::new(seed=5UL),
    )
    Some(
      BarrierPathPricer::new(
        barrier_type,
        barrier,
        arguments.rebate.unwrap(),
        option_type,
        strike,
        discounts,
        process_1d,
        uniforms,
      ),
    )
  }
  let pricer : (@montecarlo.Path) -> Double raise = path => {
    match biased_pricer {
      Some(path_pricer) => path_pricer.operator(path)
      None => bridge_pricer.unwrap().operator(path)
    }
  }
  let simulation = @framework.McSimulationBase::new(
    self.antithetic_variate,
    false,
    path_source=() => source,
    path_pricer=() => pricer,
    time_grid=() => grid,
    new_statistics=() => @statistics.GeneralStatistics::new(),
    samples=stats => stats.samples(),
    mean=stats => stats.mean(),
    error_estimate=stats => stats.error_estimate(),
    max_error=error => error,
    accumulate=(stats, value, weight) => stats.add(value, weight~),
  )
  self.simulation = Some(simulation)
  self
  .current_simulation()
  .calculate(self.required_tolerance, self.required_samples, self.max_samples)
  let statistics = self.current_simulation().sampleAccumulator()
  let instrument_results = @valuation.InstrumentEngineResults::instrument_results(
    results,
  )
  if self.low_discrepancy {
    instrument_results.set_values(value=statistics.mean())
  } else {
    instrument_results.set_values(
      value=statistics.mean(),
      error_estimate=statistics.error_estimate(),
    )
  }
}

///|
/// Builder for Monte Carlo barrier engines.
pub struct MakeMCBarrierEngine {
  priv process : @equity.GeneralizedBlackScholesProcess
  priv mut steps : Int32
  priv mut steps_per_year : Int32
  priv mut samples : Int32
  priv mut max_samples : Int32
  priv mut tolerance : Double
  priv mut brownian_bridge : Bool
  priv mut antithetic : Bool
  priv mut biased : Bool
  priv mut seed : UInt64
  priv mut low_discrepancy : Bool
}

///|
pub fn MakeMCBarrierEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> Self {
  {
    process,
    steps: @base.null(),
    steps_per_year: @base.null(),
    samples: @base.null(),
    max_samples: @base.null(),
    tolerance: @base.null(),
    brownian_bridge: false,
    antithetic: false,
    biased: false,
    seed: 0UL,
    low_discrepancy: false,
  }
}

///|
pub fn MakeMCBarrierEngine::withSteps(self : Self, steps : Int32) -> Self {
  self.steps = steps
  self
}

///|
pub fn MakeMCBarrierEngine::withStepsPerYear(
  self : Self,
  steps : Int32,
) -> Self {
  self.steps_per_year = steps
  self
}

///|
pub fn MakeMCBarrierEngine::withBrownianBridge(
  self : Self,
  enabled~ : Bool = true,
) -> Self {
  self.brownian_bridge = enabled
  self
}

///|
pub fn MakeMCBarrierEngine::withAntitheticVariate(
  self : Self,
  enabled~ : Bool = true,
) -> Self {
  self.antithetic = enabled
  self
}

///|
pub fn MakeMCBarrierEngine::withSamples(
  self : Self,
  samples : Int32,
) -> Self raise @base.QlError {
  @base.ql_require(@base.is_null(self.tolerance), "tolerance already set")
  self.samples = samples
  self
}

///|
pub fn MakeMCBarrierEngine::withAbsoluteTolerance(
  self : Self,
  tolerance : Double,
) -> Self raise @base.QlError {
  @base.ql_require(@base.is_null(self.samples), "number of samples already set")
  @base.ql_require(
    !self.low_discrepancy,
    "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = tolerance
  self
}

///|
pub fn MakeMCBarrierEngine::withMaxSamples(
  self : Self,
  samples : Int32,
) -> Self {
  self.max_samples = samples
  self
}

///|
pub fn MakeMCBarrierEngine::withBias(
  self : Self,
  enabled~ : Bool = true,
) -> Self {
  self.biased = enabled
  self
}

///|
pub fn MakeMCBarrierEngine::withSeed(self : Self, seed : UInt64) -> Self {
  self.seed = seed
  self
}

///|
pub fn MakeMCBarrierEngine::withLowDiscrepancy(self : Self) -> Self {
  self.low_discrepancy = true
  self
}

///|
pub fn MakeMCBarrierEngine::build(
  self : Self,
) -> MCBarrierEngine raise @base.QlError {
  @base.ql_require(
    !@base.is_null(self.steps) || !@base.is_null(self.steps_per_year),
    "number of steps not given",
  )
  @base.ql_require(
    @base.is_null(self.steps) || @base.is_null(self.steps_per_year),
    "number of steps overspecified",
  )
  @base.ql_require(
    !self.low_discrepancy || @base.is_null(self.tolerance),
    "chosen random generator policy does not allow an error estimate",
  )
  MCBarrierEngine::new(
    self.process,
    self.steps,
    self.steps_per_year,
    self.brownian_bridge,
    self.antithetic,
    self.samples,
    self.tolerance,
    self.max_samples,
    self.biased,
    self.seed,
    low_discrepancy=self.low_discrepancy,
  )
}

///|
pub impl @observe.Observable for MCBarrierEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for MCBarrierEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for MCBarrierEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.BarrierOptionEngine for MCBarrierEngine with fn core(self) {
  self.core
}
