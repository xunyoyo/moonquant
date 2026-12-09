// Ported from QuantLib v1.44 ql/pricingengines/cliquet/mcperformanceengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/cliquet/mcperformanceengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
/// Path pricer for performance options. The payoff is applied to each fixing
/// ratio and discounted to the corresponding fixing date.
pub struct PerformanceOptionPathPricer {
  priv option_type : @valuation.OptionType
  priv strike : Double
  priv discounts : Array[Double]
}

///|
pub fn PerformanceOptionPathPricer::new(
  option_type : @valuation.OptionType,
  strike : Double,
  discounts : Array[Double],
) -> PerformanceOptionPathPricer {
  { option_type, strike, discounts: discounts.copy(), }
}

///|
pub fn PerformanceOptionPathPricer::operator(
  self : PerformanceOptionPathPricer,
  path : @montecarlo.Path,
) -> Double raise {
  let n = path.length()
  @base.ql_require(
    n == self.discounts.length() + 1,
    "discounts/options mismatch",
  )
  let payoff = @instruments.PlainVanillaPayoff::new(
    self.option_type,
    self.strike,
  )
  let mut sum = 0.0
  for i in 2..<n {
    sum += self.discounts[i - 1] *
      @valuation.Payoff::evaluate(payoff, path.get(i) / path.get(i - 1))
  }
  sum
}

///|
/// Monte Carlo engine for performance options.
pub struct MCPerformanceEngine {
  priv core : @valuation.GenericEngine[
    @options.CliquetOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv brownian_bridge : Bool
  priv antithetic_variate : Bool
  priv required_samples : Int32
  priv required_tolerance : Double
  priv max_samples : Int32
  priv seed : UInt64
  priv mut simulation : @framework.McSimulationBase[
    @montecarlo.Path,
    Double,
    @statistics.IncrementalStatistics,
  ]?
}

///|
pub fn MCPerformanceEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
) -> MCPerformanceEngine raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    @options.CliquetOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(process),
  )
  {
    core,
    process,
    brownian_bridge,
    antithetic_variate,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    simulation: None,
  }
}

///|
pub fn MCPerformanceEngine::calculate(self : MCPerformanceEngine) -> Unit raise {
  let arguments = self.core.get_arguments()
  let exercise = arguments.exercise.unwrap()
  let process_1d : &@processes.StochasticProcess1D = self.process
  let fixing_times = arguments.reset_dates.map(date => {
    @processes.StochasticProcess1D::time(process_1d, date)
  })
  fixing_times.push(
    @processes.StochasticProcess1D::time(process_1d, exercise.last_date()),
  )
  let grid = @lattice.TimeGrid::from_iter(fixing_times.iter())
  let dimensions = grid.size() - 1
  let sequence_generator = @randomnumbers.pseudo_random().make_sequence_generator(
    dimensions,
    seed=self.seed,
  )
  let process_view = process_1d.stochastic_process_1d_as_process()
  let path_generator = @montecarlo.PathGenerator::with_time_grid(
    process_view,
    grid,
    sequence_generator,
    self.brownian_bridge,
  )
  let path_source = @montecarlo.McPathSource::from_path_generator(
    path_generator,
  )
  let payoff = arguments.payoff.unwrap()
  let risk_free = self.process.risk_free_rate().get()
  let discounts = arguments.reset_dates.map(date => risk_free.discount(date))
  discounts.push(risk_free.discount(exercise.last_date()))
  let pricer = PerformanceOptionPathPricer::new(
    @instruments.TypePayoff::option_type(payoff),
    @instruments.StrikedTypePayoff::strike(payoff),
    discounts,
  )
  let simulation = @framework.McSimulationBase::new(
    self.antithetic_variate,
    false,
    path_source=() => path_source,
    path_pricer=() => path => pricer.operator(path),
    time_grid=() => grid,
    new_statistics=@statistics.IncrementalStatistics::new,
    samples=@statistics.IncrementalStatistics::samples,
    mean=stats => stats.mean(),
    error_estimate=stats => stats.error_estimate(),
    max_error=value => value,
    accumulate=(stats, value, weight) => stats.add(value, weight~),
  )
  self.simulation = Some(simulation)
  simulation.calculate(
    self.required_tolerance,
    self.required_samples,
    self.max_samples,
  )
  let results = self.core.get_results()
  let stats = simulation.sampleAccumulator()
  results.instrument_results.set_values(
    value=stats.mean(),
    error_estimate=simulation.errorEstimate(),
  )
}

///|
/// Continues sampling the retained Monte Carlo model until its error estimate
/// reaches the requested tolerance.
pub fn MCPerformanceEngine::value(
  self : MCPerformanceEngine,
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
  min_samples~ : Int32 = 1023,
) -> Double raise {
  let simulation = match self.simulation {
    Some(simulation) => simulation
    None => @base.ql_fail("Monte Carlo simulation has not been initialized")
  }
  simulation.value(tolerance, max_samples~, min_samples~)
}

///|
/// Extends the retained Monte Carlo model to the requested total sample count.
pub fn MCPerformanceEngine::value_with_samples(
  self : MCPerformanceEngine,
  samples : Int32,
) -> Double raise {
  let simulation = match self.simulation {
    Some(simulation) => simulation
    None => @base.ql_fail("Monte Carlo simulation has not been initialized")
  }
  simulation.valueWithSamples(samples)
}

///|
/// Returns the retained model's current error estimate.
pub fn MCPerformanceEngine::error_estimate(
  self : MCPerformanceEngine,
) -> Double raise {
  let simulation = match self.simulation {
    Some(simulation) => simulation
    None => @base.ql_fail("Monte Carlo simulation has not been initialized")
  }
  simulation.errorEstimate()
}

///|
/// Returns the statistics accumulated by the retained Monte Carlo model.
pub fn MCPerformanceEngine::sample_accumulator(
  self : MCPerformanceEngine,
) -> @statistics.IncrementalStatistics raise {
  let simulation = match self.simulation {
    Some(simulation) => simulation
    None => @base.ql_fail("Monte Carlo simulation has not been initialized")
  }
  simulation.sampleAccumulator()
}

///|
pub impl @observe.Observable for MCPerformanceEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for MCPerformanceEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for MCPerformanceEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.CliquetOptionEngine for MCPerformanceEngine with fn core(self) {
  self.core
}

///|
/// Fluent builder for a pseudo-random Monte Carlo performance engine.
pub struct MakeMCPerformanceEngine {
  priv process : @equity.GeneralizedBlackScholesProcess
  priv mut brownian_bridge : Bool
  priv mut antithetic_variate : Bool
  priv mut samples : Int32
  priv mut max_samples : Int32
  priv mut tolerance : Double
  priv mut seed : UInt64
}

///|
pub fn MakeMCPerformanceEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> MakeMCPerformanceEngine {
  {
    process,
    brownian_bridge: false,
    antithetic_variate: false,
    samples: @base.null(),
    max_samples: @base.null(),
    tolerance: @base.null(),
    seed: 0,
  }
}

///|
pub fn MakeMCPerformanceEngine::with_brownian_bridge(
  self : MakeMCPerformanceEngine,
  enabled~ : Bool = true,
) -> MakeMCPerformanceEngine {
  self.brownian_bridge = enabled
  self
}

///|
pub fn MakeMCPerformanceEngine::with_antithetic_variate(
  self : MakeMCPerformanceEngine,
  enabled~ : Bool = true,
) -> MakeMCPerformanceEngine {
  self.antithetic_variate = enabled
  self
}

///|
pub fn MakeMCPerformanceEngine::with_samples(
  self : MakeMCPerformanceEngine,
  samples : Int32,
) -> MakeMCPerformanceEngine raise @base.QlError {
  @base.ql_require(@base.is_null(self.tolerance), "tolerance already set")
  self.samples = samples
  self
}

///|
pub fn MakeMCPerformanceEngine::with_absolute_tolerance(
  self : MakeMCPerformanceEngine,
  tolerance : Double,
) -> MakeMCPerformanceEngine raise @base.QlError {
  @base.ql_require(@base.is_null(self.samples), "number of samples already set")
  self.tolerance = tolerance
  self
}

///|
pub fn MakeMCPerformanceEngine::with_max_samples(
  self : MakeMCPerformanceEngine,
  samples : Int32,
) -> MakeMCPerformanceEngine {
  self.max_samples = samples
  self
}

///|
pub fn MakeMCPerformanceEngine::with_seed(
  self : MakeMCPerformanceEngine,
  seed : UInt64,
) -> MakeMCPerformanceEngine {
  self.seed = seed
  self
}

///|
pub fn MakeMCPerformanceEngine::build(
  self : MakeMCPerformanceEngine,
) -> MCPerformanceEngine raise @base.QlError {
  MCPerformanceEngine::new(
    self.process,
    self.brownian_bridge,
    self.antithetic_variate,
    self.samples,
    self.tolerance,
    self.max_samples,
    self.seed,
  )
}
