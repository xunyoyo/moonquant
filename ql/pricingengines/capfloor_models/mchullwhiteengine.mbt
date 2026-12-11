// Ported from QuantLib v1.44 ql/pricingengines/capfloor/mchullwhiteengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/capfloor/mchullwhiteengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Banca Profilo S.p.A.
// Copyright (C) 2006 StatPro Italia srl

///|
/// Path pricer for cap/floor contracts under the Hull-White model.
pub struct HullWhiteCapFloorPricer {
  priv arguments : @capfloor.CapFloorArguments
  priv model : @onefactor.HullWhite
  priv forward_measure_time : Double
  priv end_discount : Double
  priv start_times : Array[Double]
  priv end_times : Array[Double]
  priv fixing_times : Array[Double]
}

///|
pub fn HullWhiteCapFloorPricer::new(
  arguments : @capfloor.CapFloorArguments,
  model : @onefactor.HullWhite,
  forward_measure_time : Double,
) -> HullWhiteCapFloorPricer raise @base.QlError {
  let curve = @models.TermStructureConsistentModel::term_structure(model).get()
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  let day_counter = @curvebase.TermStructure::day_counter(curve)
  let start_times = Array::make(arguments.start_dates.length(), 0.0)
  for i in 0..<start_times.length() {
    start_times[i] = day_counter.year_fraction(
      reference_date,
      arguments.start_dates[i],
    )
  }
  let end_times = Array::make(arguments.end_dates.length(), 0.0)
  for i in 0..<end_times.length() {
    end_times[i] = day_counter.year_fraction(
      reference_date,
      arguments.end_dates[i],
    )
  }
  let fixing_times = Array::make(arguments.fixing_dates.length(), 0.0)
  for i in 0..<fixing_times.length() {
    fixing_times[i] = day_counter.year_fraction(
      reference_date,
      arguments.fixing_dates[i],
    )
  }
  {
    arguments: copy_cap_floor_arguments(arguments),
    model,
    forward_measure_time,
    end_discount: @yield.YieldTermStructure::discount_time(
      curve, forward_measure_time,
    ),
    start_times,
    end_times,
    fixing_times,
  }
}

///|
pub fn HullWhiteCapFloorPricer::operator(
  self : HullWhiteCapFloorPricer,
  path : @montecarlo.Path,
) -> Double raise {
  let type_ = match self.arguments.type_ {
    Some(type_) => type_
    None => @base.ql_fail("null cap/floor type")
  }
  let is_cap = type_ == @capfloor.Cap
  let n = self.fixing_times.length()
  let mut npv = 0.0
  let mut past_fixings = 0
  for i in 0..<n {
    let tau = self.arguments.accrual_times[i]
    let start = self.start_times[i]
    let end = self.end_times[i]
    let fixing = self.fixing_times[i]
    if end <= 0.0 {
      past_fixings += 1
    } else {
      let (current_libor, short_rate_at_end) = if fixing <= 0.0 {
        past_fixings += 1
        (self.arguments.forwards[i], path.get(i - past_fixings + 2))
      } else {
        let rate_at_fixing = path.get(i - past_fixings + 1)
        let rate_at_end = path.get(i - past_fixings + 2)
        let factors = @linear_algebra.QlArray::new(1, fill=rate_at_fixing)
        let d1 = @models.AffineModel::discount_bond(
          self.model,
          fixing,
          start,
          factors,
        )
        let d2 = @models.AffineModel::discount_bond(
          self.model,
          fixing,
          end,
          factors,
        )
        ((d1 / d2 - 1.0) / tau, rate_at_end)
      }
      let end_factors = @linear_algebra.QlArray::new(1, fill=short_rate_at_end)
      let accrual_factor = 1.0 /
        @models.AffineModel::discount_bond(
          self.model,
          end,
          self.forward_measure_time,
          end_factors,
        )
      let strike = if is_cap {
        self.arguments.cap_rates[i]
      } else {
        self.arguments.floor_rates[i]
      }
      let payoff = if is_cap {
        (current_libor - strike).max(0.0)
      } else {
        (strike - current_libor).max(0.0)
      }
      npv += payoff *
        tau *
        self.arguments.gearings[i] *
        self.arguments.nominals[i] *
        accrual_factor
    }
  }
  npv * self.end_discount
}

///|
/// Monte Carlo pricing with a retained accumulator for continued sampling.
pub struct MCHullWhiteCapFloorEngine[Statistics] {
  priv core : @valuation.GenericEngine[
    @capfloor.CapFloorArguments,
    @valuation.InstrumentResults,
  ]
  priv model : @onefactor.HullWhite
  priv antithetic_variate : Bool
  priv required_samples : Int32
  priv required_tolerance : Double
  priv max_samples : Int32
  priv make_path_source : (@lattice.TimeGrid) -> @montecarlo.McPathSource[
    @montecarlo.Path,
  ] raise
  priv new_statistics : () -> Statistics
  priv allows_error_estimate : Bool
  priv mut simulation : @framework.McSimulationBase[
    @montecarlo.Path,
    Double,
    Statistics,
  ]?
}

///|
/// Constructs the default PseudoRandom/Statistics specialization.
pub fn MCHullWhiteCapFloorEngine::new(
  model : @onefactor.HullWhite,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
) -> MCHullWhiteCapFloorEngine[@statistics.Statistics] raise @base.QlError {
  MCHullWhiteCapFloorEngine::with_policy(
    model,
    brownian_bridge,
    antithetic_variate,
    required_samples,
    required_tolerance,
    max_samples,
    seed,
    policy=@montecarlo.SingleVariate::pseudo_random(),
    new_statistics=@statistics.GenericRiskStatistics::new,
  )
}

///|
/// Maps the RNG and statistics template parameters to a policy and factory.
pub fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  Statistics,
] MCHullWhiteCapFloorEngine::with_policy(
  model : @onefactor.HullWhite,
  brownian_bridge : Bool,
  antithetic_variate : Bool,
  required_samples : Int32,
  required_tolerance : Double,
  max_samples : Int32,
  seed : UInt64,
  policy~ : @montecarlo.SingleVariate[Rng, Generator],
  new_statistics~ : () -> Statistics,
) -> MCHullWhiteCapFloorEngine[Statistics] raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    @capfloor.CapFloorArguments::new(),
    @valuation.InstrumentResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(model),
  )
  {
    core,
    model,
    antithetic_variate,
    required_samples,
    required_tolerance,
    max_samples,
    new_statistics,
    allows_error_estimate: policy.allows_error_estimate(),
    simulation: None,
    make_path_source: grid => {
      let curve = @models.TermStructureConsistentModel::term_structure(model)
      let reference_date = @curvebase.TermStructure::reference_date(curve.get())
      let day_counter = @curvebase.TermStructure::day_counter(curve.get())
      let arguments = core.get_arguments()
      let maturity = arguments.end_dates[arguments.end_dates.length() - 1]
      let forward_measure_time = day_counter.year_fraction(
        reference_date, maturity,
      )
      let parameters = @models.CalibratedModel::params(model)
      let process = @rates.HullWhiteForwardProcess::new(
        curve,
        parameters[0],
        parameters[1],
      )
      @rates.ForwardMeasureProcess1D::setForwardMeasureTime(
        process, forward_measure_time,
      )
      let process_1d : &@processes.StochasticProcess1D = process
      let process_view = process_1d.stochastic_process_1d_as_process()
      let sequence = policy.make_sequence_generator(grid.size() - 1, seed)
      let generator = @montecarlo.PathGenerator::with_time_grid(
        process_view, grid, sequence, brownian_bridge,
      )
      @montecarlo.McPathSource::from_path_generator(generator)
    },
  }
}

///|
/// Protected C++ pathPricer hook, public for derived engines (K0016).
pub fn[Statistics] MCHullWhiteCapFloorEngine::pathPricer(
  self : MCHullWhiteCapFloorEngine[Statistics],
) -> HullWhiteCapFloorPricer raise @base.QlError {
  let curve = @models.TermStructureConsistentModel::term_structure(self.model).get()
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  let day_counter = @curvebase.TermStructure::day_counter(curve)
  let arguments = self.core.get_arguments()
  let maturity = arguments.end_dates[arguments.end_dates.length() - 1]
  let forward_measure_time = day_counter.year_fraction(reference_date, maturity)
  HullWhiteCapFloorPricer::new(arguments, self.model, forward_measure_time)
}

///|
/// Protected C++ timeGrid hook, public for derived engines (K0016).
pub fn[Statistics] MCHullWhiteCapFloorEngine::timeGrid(
  self : MCHullWhiteCapFloorEngine[Statistics],
) -> @lattice.TimeGrid raise @base.QlError {
  let curve = @models.TermStructureConsistentModel::term_structure(self.model).get()
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  let day_counter = @curvebase.TermStructure::day_counter(curve)
  let arguments = self.core.get_arguments()
  let times : Array[Double] = []
  for fixing_date in arguments.fixing_dates {
    if fixing_date > reference_date {
      times.push(day_counter.year_fraction(reference_date, fixing_date))
    }
  }
  times.push(
    day_counter.year_fraction(
      reference_date,
      arguments.end_dates[arguments.end_dates.length() - 1],
    ),
  )
  @lattice.TimeGrid::from_iter(times.iter())
}

///|
/// Protected C++ pathGenerator hook as a regular/antithetic source (K0016).
pub fn[Statistics] MCHullWhiteCapFloorEngine::pathGenerator(
  self : MCHullWhiteCapFloorEngine[Statistics],
) -> @montecarlo.McPathSource[@montecarlo.Path] raise {
  (self.make_path_source)(self.timeGrid())
}

///|
/// Rebuilds the simulation using the current arguments, then samples it.
/// This is the inherited three-argument McSimulation::calculate entry point.
pub fn[Statistics : @statistics.ConvergenceStatisticsBase] MCHullWhiteCapFloorEngine::calculate_simulation(
  self : MCHullWhiteCapFloorEngine[Statistics],
  required_tolerance : Double,
  required_samples : Int32,
  max_samples : Int32,
) -> Unit raise {
  let grid = self.timeGrid()
  let pricer = self.pathPricer()
  let simulation = @framework.McSimulationBase::new(
    self.antithetic_variate,
    false,
    path_source=() => self.pathGenerator(),
    path_pricer=() => path => pricer.operator(path),
    time_grid=() => grid,
    new_statistics=self.new_statistics,
    samples=stats => @statistics.ConvergenceStatisticsBase::samples(stats),
    mean=stats => @statistics.ConvergenceStatisticsBase::mean(stats),
    error_estimate=stats => {
      @statistics.ConvergenceStatisticsBase::error_estimate(stats)
    },
    max_error=value => value,
    accumulate=(stats, value, weight) => {
      @statistics.ConvergenceStatisticsBase::add_sample(stats, value, weight)
    },
  )
  self.simulation = Some(simulation)
  simulation.calculate(required_tolerance, required_samples, max_samples)
}

///|
pub fn[Statistics : @statistics.ConvergenceStatisticsBase] MCHullWhiteCapFloorEngine::calculate(
  self : MCHullWhiteCapFloorEngine[Statistics],
) -> Unit raise {
  self.calculate_simulation(
    self.required_tolerance,
    self.required_samples,
    self.max_samples,
  )
  let stats = self.sample_accumulator()
  let value = @statistics.ConvergenceStatisticsBase::mean(stats)
  let results = self.core.get_results()
  let error_estimate = if self.allows_error_estimate {
    Some(@statistics.ConvergenceStatisticsBase::error_estimate(stats))
  } else {
    results.error_estimate
  }
  results.set_values(
    value~,
    error_estimate?,
    valuation_date?=results.valuation_date,
  )
}

///|
fn[Statistics] MCHullWhiteCapFloorEngine::initialized_simulation(
  self : MCHullWhiteCapFloorEngine[Statistics],
) -> @framework.McSimulationBase[@montecarlo.Path, Double, Statistics] raise @base.QlError {
  match self.simulation {
    Some(simulation) => simulation
    None => @base.ql_fail("Monte Carlo simulation has not been initialized")
  }
}

///|
pub fn[Statistics] MCHullWhiteCapFloorEngine::value(
  self : MCHullWhiteCapFloorEngine[Statistics],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
  min_samples~ : Int32 = 1023,
) -> Double raise {
  self.initialized_simulation().value(tolerance, max_samples~, min_samples~)
}

///|
pub fn[Statistics] MCHullWhiteCapFloorEngine::value_with_samples(
  self : MCHullWhiteCapFloorEngine[Statistics],
  samples : Int32,
) -> Double raise {
  self.initialized_simulation().valueWithSamples(samples)
}

///|
pub fn[Statistics] MCHullWhiteCapFloorEngine::error_estimate(
  self : MCHullWhiteCapFloorEngine[Statistics],
) -> Double raise {
  self.initialized_simulation().errorEstimate()
}

///|
pub fn[Statistics] MCHullWhiteCapFloorEngine::sample_accumulator(
  self : MCHullWhiteCapFloorEngine[Statistics],
) -> Statistics raise {
  self.initialized_simulation().sampleAccumulator()
}

///|
pub impl[Statistics] @observe.Observable for MCHullWhiteCapFloorEngine[
  Statistics,
] with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCHullWhiteCapFloorEngine[
  Statistics,
] with fn reset(self) {
  self.core.reset()
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCHullWhiteCapFloorEngine[
  Statistics,
] with fn publish_self(self) {
  @capfloor.publish_cap_floor_engine(self)
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @valuation.AbstractPricingEngine for MCHullWhiteCapFloorEngine[
  Statistics,
] with fn calculate(self) raise {
  self.calculate()
}

///|
pub impl[Statistics : @statistics.ConvergenceStatisticsBase] @capfloor.CapFloorEngine for MCHullWhiteCapFloorEngine[
  Statistics,
] with fn core(self) {
  self.core
}

///|
/// Builder carrying the RNG policy and statistics factory.
pub struct MakeMCHullWhiteCapFloorEngine[Rng, Generator, Statistics] {
  priv model : @onefactor.HullWhite
  priv policy : @montecarlo.SingleVariate[Rng, Generator]
  priv new_statistics : () -> Statistics
  priv mut brownian_bridge : Bool
  priv mut antithetic_variate : Bool
  priv mut samples : Int32
  priv mut max_samples : Int32
  priv mut tolerance : Double
  priv mut seed : UInt64
}

///|
pub fn MakeMCHullWhiteCapFloorEngine::new(
  model : @onefactor.HullWhite,
) -> MakeMCHullWhiteCapFloorEngine[
  @randomnumbers.PseudoRandom,
  @montecarlo.PseudoRandomRsgType,
  @statistics.Statistics,
] {
  MakeMCHullWhiteCapFloorEngine::with_policy(
    model,
    @montecarlo.SingleVariate::pseudo_random(),
    @statistics.GenericRiskStatistics::new,
  )
}

///|
pub fn[Rng, Generator, Statistics] MakeMCHullWhiteCapFloorEngine::with_policy(
  model : @onefactor.HullWhite,
  policy : @montecarlo.SingleVariate[Rng, Generator],
  new_statistics : () -> Statistics,
) -> MakeMCHullWhiteCapFloorEngine[Rng, Generator, Statistics] {
  {
    model,
    policy,
    new_statistics,
    brownian_bridge: false,
    antithetic_variate: false,
    samples: @base.null(),
    max_samples: @base.null(),
    tolerance: @base.null(),
    seed: 0UL,
  }
}

///|
pub fn[Rng, Generator, Statistics] MakeMCHullWhiteCapFloorEngine::withBrownianBridge(
  self : MakeMCHullWhiteCapFloorEngine[Rng, Generator, Statistics],
  enabled~ : Bool = true,
) -> MakeMCHullWhiteCapFloorEngine[Rng, Generator, Statistics] {
  self.brownian_bridge = enabled
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCHullWhiteCapFloorEngine::withSamples(
  self : MakeMCHullWhiteCapFloorEngine[Rng, Generator, Statistics],
  samples : Int32,
) -> MakeMCHullWhiteCapFloorEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.tolerance), "tolerance already set")
  self.samples = samples
  self
}

///|
pub fn[Rng : @montecarlo.MonteCarloRngPolicy, Generator, Statistics] MakeMCHullWhiteCapFloorEngine::withAbsoluteTolerance(
  self : MakeMCHullWhiteCapFloorEngine[Rng, Generator, Statistics],
  tolerance : Double,
) -> MakeMCHullWhiteCapFloorEngine[Rng, Generator, Statistics] raise @base.QlError {
  @base.ql_require(@base.is_null(self.samples), "number of samples already set")
  @base.ql_require(
    self.policy.allows_error_estimate(),
    "chosen random generator policy does not allow an error estimate",
  )
  self.tolerance = tolerance
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCHullWhiteCapFloorEngine::withMaxSamples(
  self : MakeMCHullWhiteCapFloorEngine[Rng, Generator, Statistics],
  samples : Int32,
) -> MakeMCHullWhiteCapFloorEngine[Rng, Generator, Statistics] {
  self.max_samples = samples
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCHullWhiteCapFloorEngine::withSeed(
  self : MakeMCHullWhiteCapFloorEngine[Rng, Generator, Statistics],
  seed : UInt64,
) -> MakeMCHullWhiteCapFloorEngine[Rng, Generator, Statistics] {
  self.seed = seed
  self
}

///|
pub fn[Rng, Generator, Statistics] MakeMCHullWhiteCapFloorEngine::withAntitheticVariate(
  self : MakeMCHullWhiteCapFloorEngine[Rng, Generator, Statistics],
  enabled~ : Bool = true,
) -> MakeMCHullWhiteCapFloorEngine[Rng, Generator, Statistics] {
  self.antithetic_variate = enabled
  self
}

///|
pub fn[
  Rng : @montecarlo.MonteCarloRngPolicy,
  Generator : @montecarlo.MonteCarloSequenceGenerator,
  Statistics,
] MakeMCHullWhiteCapFloorEngine::build(
  self : MakeMCHullWhiteCapFloorEngine[Rng, Generator, Statistics],
) -> MCHullWhiteCapFloorEngine[Statistics] raise @base.QlError {
  MCHullWhiteCapFloorEngine::with_policy(
    self.model,
    self.brownian_bridge,
    self.antithetic_variate,
    self.samples,
    self.tolerance,
    self.max_samples,
    self.seed,
    policy=self.policy,
    new_statistics=self.new_statistics,
  )
}
