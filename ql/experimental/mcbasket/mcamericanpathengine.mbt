// Ported from QuantLib v1.44 ql/experimental/mcbasket/mcamericanpathengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Andrea Odetti

///|
/// Least-squares Monte Carlo engine for early-exercise path options.
/// The configuration fields correspond to C++ protected members.
pub struct MCAmericanPathEngine {
  process : @multi.StochasticProcessArray
  time_steps : Int32
  time_steps_per_year : Int32
  brownian_bridge : Bool
  required_samples : Int32
  required_tolerance : Double
  max_samples : Int32
  seed : UInt64
  calibration_samples : Int32
  priv core : @valuation.GenericEngine[
    PathMultiAssetOptionArguments,
    PathMultiAssetOptionResults,
  ]
  priv make_path_source : (@lattice.TimeGrid, UInt64, Bool) -> @montecarlo.McPathSource[
    @montecarlo.MultiPath,
  ] raise
  priv allows_error_estimate : Bool
  priv antithetic_variate : Bool
  priv control_variate : Bool
  priv make_lsm_pricer : ((MCAmericanPathEngine) -> &LongstaffSchwartzMultiPathPricerBehavior raise)?
  priv control_value : (() -> Double raise)?
  priv control_path_pricer : (() -> ((@montecarlo.MultiPath) -> Double raise) raise)?
  priv control_path_source : (() -> @montecarlo.McPathSource[
    @montecarlo.MultiPath,
  ] raise)?
  priv mut current_pricer : &LongstaffSchwartzMultiPathPricerBehavior?
  priv mut simulation : @framework.McSimulationBase[
    @montecarlo.MultiPath,
    Double,
    @statistics.Statistics,
  ]?
}

///|
pub fn MCAmericanPathEngine::new(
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
  calibration_samples~ : Int32 = @base.QL_MAX_INTEGER,
) -> Self raise @base.QlError {
  MCAmericanPathEngine::with_rng(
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
    @montecarlo.MultiVariate::pseudo_random(),
    calibration_samples~,
  )
}

///|
/// The optional callbacks specialize the C++ protected pricing hooks.
pub fn[
  R : @montecarlo.MonteCarloRngPolicy,
  G : @montecarlo.MonteCarloSequenceGenerator,
] MCAmericanPathEngine::with_rng(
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
  rng : @montecarlo.MultiVariate[R, G],
  calibration_samples~ : Int32 = @base.QL_MAX_INTEGER,
  lsm_path_pricer? : (MCAmericanPathEngine) -> &LongstaffSchwartzMultiPathPricerBehavior raise,
  control_value? : () -> Double raise,
  control_path_pricer? : () -> ((@montecarlo.MultiPath) -> Double raise) raise,
  control_path_source? : () -> @montecarlo.McPathSource[@montecarlo.MultiPath] raise,
) -> Self raise @base.QlError {
  let steps_given = !@base.is_null(time_steps)
  let steps_per_year_given = !@base.is_null(time_steps_per_year)
  @base.ql_require(
    steps_given || steps_per_year_given,
    "no time steps provided",
  )
  @base.ql_require(
    !(steps_given && steps_per_year_given),
    "both time steps and time steps per year were provided",
  )
  @base.ql_require(
    time_steps > 0,
    "timeSteps must be positive, \{time_steps} not allowed",
  )
  @base.ql_require(
    time_steps_per_year > 0,
    "timeStepsPerYear must be positive, \{time_steps_per_year} not allowed",
  )
  let core = @valuation.GenericEngine::new(
    PathMultiAssetOptionArguments::new(),
    PathMultiAssetOptionResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @processes.StochasticProcess::node(process),
  )
  {
    process,
    time_steps,
    time_steps_per_year,
    brownian_bridge,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    calibration_samples: if @base.is_null(calibration_samples) {
      2048
    } else {
      calibration_samples
    },
    core,
    make_path_source: (grid, seed, bridge) => {
      let dimension = @processes.StochasticProcess::factors(process) *
        (grid.size() - 1)
      let sequence = rng.make_sequence_generator(dimension, seed)
      @montecarlo.McPathSource::from_multi_path_generator(
        @montecarlo.MultiPathGenerator::new(
          process,
          grid,
          sequence,
          brownian_bridge=bridge,
        ),
      )
    },
    allows_error_estimate: rng.allows_error_estimate(),
    antithetic_variate,
    control_variate,
    make_lsm_pricer: lsm_path_pricer,
    control_value,
    control_path_pricer,
    control_path_source,
    current_pricer: None,
    simulation: None,
  }
}

///|
/// C++ protected time grid, with all fixing times mandatory.
pub fn MCAmericanPathEngine::time_grid(
  self : Self,
) -> @lattice.TimeGrid raise @base.QlError {
  let fixing_times = self.core.get_arguments().fixing_dates.map(date => {
    self.process.time(date)
  })
  let steps = if @base.is_null(self.time_steps) {
    // The C++ steps-per-year branch calls back() on the fixing times.
    @base.ql_require(!fixing_times.is_empty(), "empty time sequence")
    (self.time_steps_per_year.to_double() *
    fixing_times[fixing_times.length() - 1]).to_int()
  } else {
    self.time_steps
  }
  @lattice.TimeGrid::from_iter_with_steps(fixing_times.iter(), steps)
}

///|
/// C++ protected factory for the multipath regression pricer.
pub fn MCAmericanPathEngine::lsm_path_pricer(
  self : Self,
) -> LongstaffSchwartzMultiPathPricer raise @base.QlError {
  @base.ql_require(self.process.size() > 0, "Stochastic process array required")
  let process = @equity.as_generalized_black_scholes_process(
    self.process.process(0),
  )
  @base.ql_require(
    process is Some(_),
    "generalized Black-Scholes process required",
  )
  let grid = self.time_grid()
  let times = grid.mandatory_times()
  let args = self.core.get_arguments()
  @base.ql_require(
    args.fixing_dates.length() == times.length(),
    "Invalid dates/times",
  )
  let risk_free_rate = process.unwrap().risk_free_rate()
  let time_positions : Array[Int32] = []
  let discount_factors = @linear_algebra.QlArray::new(times.length())
  let forward_curves : Array[@observe.Handle[&@yield.YieldTermStructure]] = []
  // QuantLib v1.44 pairs the sorted mandatory times with the input fixing dates by index.
  for i, t in times {
    time_positions.push(grid.index(t))
    discount_factors[i] = risk_free_rate.get().discount_time(t)
    let curve = @yield.ImpliedTermStructure::new(
      risk_free_rate,
      args.fixing_dates[i],
    )
    let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    handle.link_to(Some(curve))
    forward_curves.push(handle)
  }
  guard args.payoff is Some(payoff) else { @base.ql_fail("no payoff given") }
  LongstaffSchwartzMultiPathPricer::new(
    payoff,
    time_positions,
    forward_curves,
    discount_factors,
    2,
    Monomial,
  )
}

///|
/// C++ protected generator hook. A new source starts from the configured seed.
pub fn MCAmericanPathEngine::path_generator(
  self : Self,
) -> @montecarlo.McPathSource[@montecarlo.MultiPath] raise {
  (self.make_path_source)(self.time_grid(), self.seed, self.brownian_bridge)
}

///|
/// C++ protected accessor for the pricer built by the current calculation.
pub fn MCAmericanPathEngine::path_pricer(
  self : Self,
) -> &LongstaffSchwartzMultiPathPricerBehavior raise @base.QlError {
  @base.ql_require(self.current_pricer is Some(_), "path pricer unknown")
  self.current_pricer.unwrap()
}

///|
fn MCAmericanPathEngine::calculate(self : Self) -> Unit raise {
  let pricer : &LongstaffSchwartzMultiPathPricerBehavior = match
    self.make_lsm_pricer {
    Some(make) => make(self)
    None => self.lsm_path_pricer()
  }
  self.current_pricer = Some(pricer)
  self.run_simulation(
    @base.null(),
    self.calibration_samples,
    @base.null(),
    calibrating=true,
  )
  pricer.calibrate()

  // QuantLib v1.44 McSimulation::calculate (mcsimulation.hpp:183-192)
  // replaces mcModel_ with a fresh generator and accumulator. The calibrated
  // pricer survives the replacement.
  self.calculate_mc(
    self.required_tolerance,
    self.required_samples,
    self.max_samples,
  )
  let simulation = self.active_simulation()
  let results = self.core.get_results().instrument_results
  let value = @statistics.ConvergenceStatisticsBase::mean(
    simulation.sampleAccumulator(),
  )
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
  if self.allows_error_estimate {
    results.set_values(
      value~,
      error_estimate=simulation.errorEstimate(),
      valuation_date?=results.valuation_date,
    )
  }
}

///|
/// Restarts the inherited Monte Carlo simulation with the current pricer.
pub fn MCAmericanPathEngine::calculate_mc(
  self : Self,
  required_tolerance : Double,
  required_samples : Int32,
  max_samples : Int32,
) -> Unit raise {
  self.run_simulation(
    required_tolerance,
    required_samples,
    max_samples,
    calibrating=false,
  )
}

///|
fn MCAmericanPathEngine::run_simulation(
  self : Self,
  required_tolerance : Double,
  required_samples : Int32,
  max_samples : Int32,
  calibrating~ : Bool,
) -> Unit raise {
  @base.ql_require(
    !@base.is_null(required_tolerance) || !@base.is_null(required_samples),
    "neither tolerance nor number of samples set",
  )
  // McSimulation checks the control hooks before initializing a pricing model.
  let control_variate = self.control_variate && !calibrating
  let (control_value, control_pricer, control_source) = if control_variate {
    @base.ql_require(
      self.control_value is Some(_),
      "engine does not provide control-variation price",
    )
    let value = self.control_value.unwrap()()
    @base.ql_require(
      !@base.is_null(value),
      "engine does not provide control-variation price",
    )
    @base.ql_require(
      self.control_path_pricer is Some(_),
      "engine does not provide control-variation path pricer",
    )
    let pricer = self.control_path_pricer.unwrap()()
    let source = self.control_path_source.map(make => make())
    let source_hook : (() -> @montecarlo.McPathSource[@montecarlo.MultiPath] raise)? = source.map(source => {
        () => source
      },
    )
    (Some(value), Some(() => pricer), source_hook)
  } else {
    (None, None, None)
  }
  let grid = self.time_grid()
  let source = (self.make_path_source)(grid, self.seed, self.brownian_bridge)
  let pricer = self.path_pricer()
  // The C++ calibration only adds samples. McSimulation also requests a mean
  // after fixed-size sampling, even when the calibration sample count is zero.
  let collecting = @ref.Ref(calibrating)
  defer {
    collecting.val = false
  }
  let simulation = @framework.McSimulationBase::new(
    self.antithetic_variate,
    control_variate,
    path_source=() => source,
    path_pricer=() => path => pricer.call(path),
    time_grid=() => grid,
    new_statistics=@statistics.Statistics::new,
    samples=statistics => {
      @statistics.ConvergenceStatisticsBase::samples(statistics)
    },
    mean=statistics => {
      if collecting.val {
        0.0
      } else {
        @statistics.ConvergenceStatisticsBase::mean(statistics)
      }
    },
    error_estimate=statistics => {
      @statistics.ConvergenceStatisticsBase::error_estimate(statistics)
    },
    max_error=error => error,
    accumulate=(statistics, value, weight) => statistics.add(value, weight~),
    control_path_pricer?=control_pricer,
    control_path_source?=control_source,
    control_value?,
  )
  self.simulation = Some(simulation)
  simulation.calculate(required_tolerance, required_samples, max_samples)
}

///|
fn MCAmericanPathEngine::active_simulation(
  self : Self,
) -> @framework.McSimulationBase[
  @montecarlo.MultiPath,
  Double,
  @statistics.Statistics,
] raise @base.QlError {
  guard self.simulation is Some(simulation) else {
    @base.ql_fail("simulation has not been run yet")
  }
  simulation
}

///|
pub fn MCAmericanPathEngine::value(
  self : Self,
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
  min_samples~ : Int32 = 1023,
) -> Double raise {
  self.active_simulation().value(tolerance, max_samples~, min_samples~)
}

///|
pub fn MCAmericanPathEngine::value_with_samples(
  self : Self,
  samples : Int32,
) -> Double raise {
  self.active_simulation().valueWithSamples(samples)
}

///|
pub fn MCAmericanPathEngine::error_estimate(self : Self) -> Double raise {
  self.active_simulation().errorEstimate()
}

///|
/// Returns an independent copy of the weighted pricing samples.
pub fn MCAmericanPathEngine::sample_accumulator(
  self : Self,
) -> @statistics.Statistics raise {
  let statistics = self.active_simulation().sampleAccumulator()
  let copy = @statistics.Statistics::new()
  for (value, weight) in statistics.base_statistics().data() {
    copy.add(value, weight~)
  }
  copy
}

///|
pub impl @observe.Observable for MCAmericanPathEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for MCAmericanPathEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for MCAmericanPathEngine with fn calculate(
  self,
) raise {
  MCAmericanPathEngine::calculate(self)
}

///|
pub impl PathMultiAssetOptionEngine for MCAmericanPathEngine with fn core(self) {
  self.core
}

///|
/// Monte Carlo American path-engine factory.
pub struct MakeMCAmericanPathEngine[R, G] {
  priv process : @multi.StochasticProcessArray
  priv rng : @montecarlo.MultiVariate[R, G]
  priv mut steps : Int32
  priv mut steps_per_year : Int32
  priv mut brownian_bridge : Bool
  priv mut antithetic_variate : Bool
  priv mut control_variate : Bool
  priv mut samples : Int32
  priv mut tolerance : Double
  priv mut max_samples : Int32
  priv mut seed : UInt64
  priv mut calibration_samples : Int32
}

///|
pub fn MakeMCAmericanPathEngine::new(
  process : @multi.StochasticProcessArray,
) -> Self[@randomnumbers.PseudoRandom, @montecarlo.PseudoRandomRsgType] {
  MakeMCAmericanPathEngine::with_rng(
    process,
    @montecarlo.MultiVariate::pseudo_random(),
  )
}

///|
pub fn[R, G] MakeMCAmericanPathEngine::with_rng(
  process : @multi.StochasticProcessArray,
  rng : @montecarlo.MultiVariate[R, G],
) -> Self[R, G] {
  {
    process,
    rng,
    steps: @base.null(),
    steps_per_year: @base.null(),
    brownian_bridge: false,
    antithetic_variate: false,
    control_variate: false,
    samples: @base.null(),
    tolerance: @base.null(),
    max_samples: @base.null(),
    seed: 0,
    calibration_samples: @base.null(),
  }
}

///|
pub fn[R, G] MakeMCAmericanPathEngine::withSteps(
  self : Self[R, G],
  steps : Int32,
) -> Self[R, G] {
  self.steps = steps
  self
}

///|
pub fn[R, G] MakeMCAmericanPathEngine::withStepsPerYear(
  self : Self[R, G],
  steps : Int32,
) -> Self[R, G] {
  self.steps_per_year = steps
  self
}

///|
pub fn[R, G] MakeMCAmericanPathEngine::withBrownianBridge(
  self : Self[R, G],
  enabled~ : Bool = true,
) -> Self[R, G] {
  self.brownian_bridge = enabled
  self
}

///|
pub fn[R, G] MakeMCAmericanPathEngine::withAntitheticVariate(
  self : Self[R, G],
  enabled~ : Bool = true,
) -> Self[R, G] {
  self.antithetic_variate = enabled
  self
}

///|
pub fn[R, G] MakeMCAmericanPathEngine::withControlVariate(
  self : Self[R, G],
  enabled~ : Bool = true,
) -> Self[R, G] {
  self.control_variate = enabled
  self
}

///|
pub fn[R, G] MakeMCAmericanPathEngine::withSamples(
  self : Self[R, G],
  samples : Int32,
) -> Self[R, G] raise @base.QlError {
  @base.ql_require(@base.is_null(self.tolerance), "tolerance already set")
  self.samples = samples
  self
}

///|
pub fn[R : @montecarlo.MonteCarloRngPolicy, G] MakeMCAmericanPathEngine::withAbsoluteTolerance(
  self : Self[R, G],
  tolerance : Double,
) -> Self[R, G] raise @base.QlError {
  @base.ql_require(@base.is_null(self.samples), "number of samples already set")
  @base.ql_require(
    self.rng.allows_error_estimate(),
    "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = tolerance
  self
}

///|
pub fn[R, G] MakeMCAmericanPathEngine::withMaxSamples(
  self : Self[R, G],
  samples : Int32,
) -> Self[R, G] {
  self.max_samples = samples
  self
}

///|
pub fn[R, G] MakeMCAmericanPathEngine::withSeed(
  self : Self[R, G],
  seed : UInt64,
) -> Self[R, G] {
  self.seed = seed
  self
}

///|
pub fn[R, G] MakeMCAmericanPathEngine::withCalibrationSamples(
  self : Self[R, G],
  samples : Int32,
) -> Self[R, G] {
  self.calibration_samples = samples
  self
}

///|
/// Builds a pricing engine, corresponding to the C++ conversion operator.
pub fn[
  R : @montecarlo.MonteCarloRngPolicy,
  G : @montecarlo.MonteCarloSequenceGenerator,
] MakeMCAmericanPathEngine::build(
  self : Self[R, G],
) -> MCAmericanPathEngine raise @base.QlError {
  let steps_given = !@base.is_null(self.steps)
  let steps_per_year_given = !@base.is_null(self.steps_per_year)
  @base.ql_require(
    steps_given || steps_per_year_given,
    "number of steps not given",
  )
  @base.ql_require(
    !(steps_given && steps_per_year_given),
    "number of steps overspecified",
  )
  MCAmericanPathEngine::with_rng(
    self.process,
    self.steps,
    self.steps_per_year,
    self.brownian_bridge,
    self.antithetic_variate,
    self.control_variate,
    self.samples,
    self.tolerance,
    self.max_samples,
    self.seed,
    self.rng,
    calibration_samples=self.calibration_samples,
  )
}
