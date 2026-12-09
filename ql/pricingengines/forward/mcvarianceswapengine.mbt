// Ported from QuantLib v1.44 ql/pricingengines/forward/mcvarianceswapengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Warren Chou

///|
/// Monte Carlo engine for variance swaps using integrated instantaneous variance.
pub struct MCVarianceSwapEngine {
  core : @valuation.GenericEngine[
    @options.VarianceSwapArguments,
    @options.VarianceSwapResults,
  ]
  process : @equity.GeneralizedBlackScholesProcess
  time_steps : Int32
  time_steps_per_year : Int32
  brownian_bridge : Bool
  antithetic_variate : Bool
  required_samples : Int32
  required_tolerance : Double
  max_samples : Int32
  seed : UInt64
}

///|
pub fn MCVarianceSwapEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  time_steps : Int32,
  time_steps_per_year : Int32,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
) -> Self raise @base.QlError {
  @base.ql_require(
    !@base.is_null(time_steps) || !@base.is_null(time_steps_per_year),
    "no time steps provided",
  )
  @base.ql_require(
    @base.is_null(time_steps) || @base.is_null(time_steps_per_year),
    "both time steps and time steps per year were provided",
  )
  @base.ql_require(time_steps != 0, "timeSteps must be positive")
  @base.ql_require(
    time_steps_per_year != 0,
    "timeStepsPerYear must be positive",
  )
  let core = @valuation.GenericEngine::new(
    @options.VarianceSwapArguments::new(),
    @options.VarianceSwapResults::new(),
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
    seed,
  }
}

///|
pub fn MCVarianceSwapEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.core.get_arguments()
  let results = self.core.get_results()
  @valuation.PricingEngineResults::reset(results)
  @valuation.PricingEngineArguments::validate(arguments)
  let maturity = arguments.maturity_date.unwrap()
  let end_time = @processes.StochasticProcess1D::time(self.process, maturity)
  let steps = if !@base.is_null(self.time_steps) {
    self.time_steps
  } else {
    @cmp.maximum((self.time_steps_per_year.to_double() * end_time).to_int(), 1)
  }
  let grid = @lattice.TimeGrid::new(end_time, steps)
  let process = VarianceStochasticProcess::{
    base: @processes.StochasticProcessBase::new(),
    process: self.process,
  }
  let rng = @montecarlo.SingleVariate::pseudo_random()
  let generator = @montecarlo.PathGenerator::new(
    process,
    end_time,
    steps,
    rng.make_sequence_generator(steps, self.seed),
    self.brownian_bridge,
  )
  let source = @montecarlo.McPathSource::from_path_generator(generator)
  let process = self.process
  let path_pricer = VariancePathPricer::new(process)
  let simulation = @framework.McSimulationBase::new(
    self.antithetic_variate,
    false,
    path_source=() => source,
    path_pricer=() => path => path_pricer.operator(path),
    time_grid=() => grid,
    new_statistics=() => @statistics.GeneralStatistics::new(),
    samples=stats => @statistics.GeneralStatistics::samples(stats),
    mean=stats => @statistics.GeneralStatistics::mean(stats),
    error_estimate=stats => @statistics.GeneralStatistics::error_estimate(stats),
    max_error=error => error,
    accumulate=fn(stats, sample_value, weight) raise {
      @statistics.GeneralStatistics::add(stats, sample_value, weight~)
    },
  )
  simulation.calculate(
    self.required_tolerance,
    self.required_samples,
    self.max_samples,
  )
  let stats = simulation.sampleAccumulator()
  let variance = @statistics.GeneralStatistics::mean(stats)
  results.set_variance(variance)
  let risk_free_discount = self.process
    .risk_free_rate()
    .get()
    .discount(maturity)
  let sign = match arguments.position.unwrap() {
    @valuation.Position::Long => 1.0
    @valuation.Position::Short => -1.0
  }
  let multiplier = sign * risk_free_discount * arguments.notional.unwrap()
  results.base_results.set_values(
    value=multiplier * (variance - arguments.strike.unwrap()),
    error_estimate=multiplier *
      @statistics.GeneralStatistics::error_estimate(stats),
  )
}

///|
priv struct VarianceStochasticProcess {
  base : @processes.StochasticProcessBase
  process : @equity.GeneralizedBlackScholesProcess
}

///|
impl @observe.Observable for VarianceStochasticProcess with fn node(self) {
  @observe.Observable::node(self.process)
}

///|
impl @processes.StochasticProcess for VarianceStochasticProcess with fn base(
  self,
) {
  self.base
}

///|
impl @processes.StochasticProcess for VarianceStochasticProcess with fn as_stochastic_process_1d(
  self,
) {
  Some(self.process)
}

///|
impl @processes.StochasticProcess for VarianceStochasticProcess with fn size(
  _self,
) {
  1
}

///|
impl @processes.StochasticProcess for VarianceStochasticProcess with fn initial_values(
  self,
) raise {
  let values = @linear_algebra.QlArray::new(1)
  values.set(0, @processes.StochasticProcess1D::x0(self.process))
  values
}

///|
impl @processes.StochasticProcess for VarianceStochasticProcess with fn drift(
  self,
  time,
  state,
) raise {
  let values = @linear_algebra.QlArray::new(1)
  values.set(
    0,
    @processes.StochasticProcess1D::drift(self.process, time, state[0]),
  )
  values
}

///|
impl @processes.StochasticProcess for VarianceStochasticProcess with fn diffusion(
  self,
  time,
  state,
) raise {
  let values = @linear_algebra.Matrix::new(1, 1)
  values.set(
    (0, 0),
    @processes.StochasticProcess1D::diffusion(self.process, time, state[0]),
  )
  values
}

///|
/// Prices a simulated path by averaging its instantaneous variance over time.
pub struct VariancePathPricer {
  process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn VariancePathPricer::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> Self {
  { process, }
}

///|
pub fn VariancePathPricer::operator(
  self : Self,
  path : @montecarlo.Path,
) -> Double raise {
  @base.ql_require(!path.empty(), "the path cannot be empty")
  let grid = path.time_grid()
  let t0 = grid.front()
  let end_time = grid.back()
  let dt = grid.dt(0)
  let interval_count = (end_time / dt).to_int()
  let integrator = @integrals.SegmentIntegral::new(interval_count)
  let integral = @integrals.Integrator::integrate(
    integrator,
    time => {
      let i = (time / dt).to_int()
      let sigma = @processes.StochasticProcess1D::diffusion(
        self.process,
        time,
        path[i],
      )
      sigma * sigma
    },
    t0,
    end_time,
  )
  integral / end_time
}

///|
pub impl @observe.Observable for MCVarianceSwapEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for MCVarianceSwapEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for MCVarianceSwapEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.VarianceSwapEngine for MCVarianceSwapEngine with fn core(self) {
  self.core
}

///|
/// Builder for a pseudo-random Monte Carlo variance swap engine.
pub struct MakeMCVarianceSwapEngine {
  process : @equity.GeneralizedBlackScholesProcess
  mut steps : Int32
  mut steps_per_year : Int32
  mut samples : Int32
  mut max_samples : Int32
  mut tolerance : Double
  mut brownian_bridge : Bool
  mut antithetic : Bool
  mut seed : UInt64
}

///|
pub fn MakeMCVarianceSwapEngine::new(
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
    seed: 0UL,
  }
}

///|
pub fn MakeMCVarianceSwapEngine::withSteps(self : Self, steps : Int32) -> Self {
  self.steps = steps
  self
}

///|
pub fn MakeMCVarianceSwapEngine::withStepsPerYear(
  self : Self,
  steps : Int32,
) -> Self {
  self.steps_per_year = steps
  self
}

///|
pub fn MakeMCVarianceSwapEngine::withBrownianBridge(
  self : Self,
  enabled~ : Bool = true,
) -> Self {
  self.brownian_bridge = enabled
  self
}

///|
pub fn MakeMCVarianceSwapEngine::withSamples(
  self : Self,
  samples : Int32,
) -> Self raise @base.QlError {
  @base.ql_require(@base.is_null(self.tolerance), "tolerance already set")
  self.samples = samples
  self
}

///|
pub fn MakeMCVarianceSwapEngine::withAbsoluteTolerance(
  self : Self,
  tolerance : Double,
) -> Self raise @base.QlError {
  @base.ql_require(@base.is_null(self.samples), "number of samples already set")
  self.tolerance = tolerance
  self
}

///|
pub fn MakeMCVarianceSwapEngine::withMaxSamples(
  self : Self,
  samples : Int32,
) -> Self {
  self.max_samples = samples
  self
}

///|
pub fn MakeMCVarianceSwapEngine::withSeed(self : Self, seed : UInt64) -> Self {
  self.seed = seed
  self
}

///|
pub fn MakeMCVarianceSwapEngine::withAntitheticVariate(
  self : Self,
  enabled~ : Bool = true,
) -> Self {
  self.antithetic = enabled
  self
}

///|
pub fn MakeMCVarianceSwapEngine::build(
  self : Self,
) -> MCVarianceSwapEngine raise @base.QlError {
  @base.ql_require(
    !@base.is_null(self.steps) || !@base.is_null(self.steps_per_year),
    "number of steps not given",
  )
  @base.ql_require(
    @base.is_null(self.steps) || @base.is_null(self.steps_per_year),
    "number of steps overspecified",
  )
  MCVarianceSwapEngine::new(
    self.process,
    self.steps,
    self.steps_per_year,
    self.brownian_bridge,
    self.antithetic,
    self.samples,
    self.tolerance,
    self.max_samples,
    self.seed,
  )
}
