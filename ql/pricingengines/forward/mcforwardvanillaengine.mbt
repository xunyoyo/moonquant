// Ported from QuantLib v1.44 ql/pricingengines/forward/mcforwardvanillaengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
/// Monte Carlo engine for forward-starting vanilla options.
pub struct MCForwardVanillaEngine {
  core : @valuation.GenericEngine[
    @options.ForwardOptionArguments[@valuation.OptionArguments],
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
  seed : UInt64
}

///|
pub fn MCForwardVanillaEngine::new(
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
    @options.ForwardOptionArguments::for_vanilla(),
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
    seed,
  }
}

///|
pub fn MCForwardVanillaEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.core.get_arguments()
  let results = self.core.get_results()
  @valuation.PricingEngineResults::reset(results)
  @valuation.PricingEngineArguments::validate(arguments)
  let exercise = arguments.base_arguments.exercise.unwrap()
  let reset_date = arguments.reset_date.unwrap()
  let reset_time = @processes.StochasticProcess1D::time(
    self.process,
    reset_date,
  )
  let expiry = @valuation.Exercise::last_date(exercise)
  let expiry_time = @processes.StochasticProcess1D::time(self.process, expiry)
  let total_steps = if !@base.is_null(self.time_steps) {
    self.time_steps
  } else {
    (self.time_steps_per_year.to_double() * expiry_time).to_int()
  }
  let grid = @lattice.TimeGrid::from_iter_with_steps(
    [reset_time, expiry_time].iter(),
    total_steps,
  )
  let process = VarianceStochasticProcess::{
    base: @processes.StochasticProcessBase::new(),
    process: self.process,
  }
  let rng = @montecarlo.SingleVariate::pseudo_random()
  let generator = @montecarlo.PathGenerator::with_time_grid(
    process,
    grid,
    rng.make_sequence_generator(grid.size() - 1, self.seed),
    self.brownian_bridge,
  )
  let source = @montecarlo.McPathSource::from_path_generator(generator)
  let payoff = arguments.base_arguments.payoff.unwrap()
  let striked_payoff = @instruments.as_striked_type_payoff(payoff).unwrap()
  let reset_index = grid.closest_index(reset_time)
  let discount = self.process.risk_free_rate().get().discount(expiry)
  let moneyness = arguments.moneyness.unwrap()
  let simulation = @framework.McSimulationBase::new(
    self.antithetic_variate,
    false,
    path_source=() => source,
    path_pricer=() => {
      path => {
        match @instruments.TypePayoff::option_type(striked_payoff) {
          @valuation.OptionType::Call =>
            @math.maximum(path.back() - moneyness * path[reset_index], 0.0) *
            discount
          @valuation.OptionType::Put =>
            @math.maximum(moneyness * path[reset_index] - path.back(), 0.0) *
            discount
        }
      }
    },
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
  results.instrument_results.set_values(
    value=@statistics.GeneralStatistics::mean(stats),
    error_estimate=@statistics.GeneralStatistics::error_estimate(stats),
  )
}

///|
pub impl @observe.Observable for MCForwardVanillaEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for MCForwardVanillaEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for MCForwardVanillaEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.ForwardVanillaOptionEngine for MCForwardVanillaEngine with fn core(
  self,
) {
  self.core
}
