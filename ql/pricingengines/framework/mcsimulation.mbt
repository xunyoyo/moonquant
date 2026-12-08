// Ported from QuantLib v1.44 ql/pricingengines/mcsimulation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2007 StatPro Italia srl

///|
/// Shared state and callbacks for a Monte Carlo engine. The model and flags
/// correspond to protected C++ members of `McSimulation`.
pub struct McSimulationBase[PathType, ResultType, Statistics] {
  priv mut mc_model : @montecarlo.MonteCarloModel[
    PathType,
    ResultType,
    Statistics,
  ]?
  priv antithetic_variate : Bool
  priv control_variate : Bool
  priv path_source : () -> @montecarlo.McPathSource[PathType] raise
  priv path_pricer : () -> (PathType) -> ResultType raise
  priv time_grid : () -> @lattice.TimeGrid
  priv control_path_pricer : (() -> (PathType) -> ResultType raise)?
  priv control_path_source : (() -> @montecarlo.McPathSource[PathType] raise)?
  priv control_pricing_engine : &@valuation.AbstractPricingEngine?
  priv control_value : ResultType?
  priv control_value_provider : (() -> ResultType raise)?
  priv new_statistics : () -> Statistics
  priv samples : (Statistics) -> Int32
  priv mean : (Statistics) -> ResultType raise
  priv error_estimate : (Statistics) -> ResultType raise
  priv max_error : (ResultType) -> Double
  priv accumulate : (Statistics, ResultType, Double) -> Unit raise
}

///|
/// Type exposed as the C++ `McSimulation` base class.
pub type McSimulation[PathType, ResultType, Statistics] = McSimulationBase[
  PathType,
  ResultType,
  Statistics,
]

///|
/// Constructs shared simulation state and the hooks supplied by a derived engine.
pub fn[PathType, ResultType, Statistics] McSimulationBase::new(
  antithetic_variate : Bool,
  control_variate : Bool,
  path_source~ : () -> @montecarlo.McPathSource[PathType] raise,
  path_pricer~ : () -> (PathType) -> ResultType raise,
  time_grid~ : () -> @lattice.TimeGrid,
  new_statistics~ : () -> Statistics,
  samples~ : (Statistics) -> Int32,
  mean~ : (Statistics) -> ResultType raise,
  error_estimate~ : (Statistics) -> ResultType raise,
  max_error~ : (ResultType) -> Double,
  accumulate~ : (Statistics, ResultType, Double) -> Unit raise,
  control_path_pricer? : () -> (PathType) -> ResultType raise,
  control_path_source? : () -> @montecarlo.McPathSource[PathType] raise,
  control_pricing_engine? : &@valuation.AbstractPricingEngine,
  control_value? : ResultType,
  control_value_provider? : () -> ResultType raise,
) -> McSimulationBase[PathType, ResultType, Statistics] {
  {
    mc_model: None,
    antithetic_variate,
    control_variate,
    path_source,
    path_pricer,
    time_grid,
    control_path_pricer,
    control_path_source,
    control_pricing_engine,
    control_value,
    control_value_provider,
    new_statistics,
    samples,
    mean,
    error_estimate,
    max_error,
    accumulate,
  }
}

///|
/// Protected C++ path generator hook, represented as the package's paired
/// regular and antithetic path source.
pub fn[PathType, ResultType, Statistics] McSimulationBase::path_generator(
  self : McSimulationBase[PathType, ResultType, Statistics],
) -> @montecarlo.McPathSource[PathType] raise {
  (self.path_source)()
}

///|
/// Protected C++ path pricer hook.
pub fn[PathType, ResultType, Statistics] McSimulationBase::path_pricer(
  self : McSimulationBase[PathType, ResultType, Statistics],
) -> (PathType) -> ResultType raise {
  (self.path_pricer)()
}

///|
/// Protected C++ time-grid hook.
pub fn[PathType, ResultType, Statistics] McSimulationBase::time_grid(
  self : McSimulationBase[PathType, ResultType, Statistics],
) -> @lattice.TimeGrid {
  (self.time_grid)()
}

///|
/// Returns the protected control-variation pricing engine, if supplied.
pub fn[PathType, ResultType, Statistics] McSimulationBase::control_pricing_engine(
  self : McSimulationBase[PathType, ResultType, Statistics],
) -> &@valuation.AbstractPricingEngine? {
  self.control_pricing_engine
}

///|
/// Simulates until the requested absolute error is met.
pub fn[PathType, ResultType : @montecarlo.McResult, Statistics] McSimulationBase::value(
  self : McSimulationBase[PathType, ResultType, Statistics],
  tolerance : Double,
  max_samples~ : Int32 = @base.QL_MAX_INTEGER,
  min_samples~ : Int32 = 1023,
) -> ResultType raise {
  let model = self.mc_model.unwrap()
  let mut sample_number = (self.samples)(model.sampleAccumulator())
  if sample_number < min_samples {
    model.addSamples(min_samples - sample_number)
    sample_number = (self.samples)(model.sampleAccumulator())
  }
  let mut error = (self.error_estimate)(model.sampleAccumulator())
  while (self.max_error)(error) > tolerance {
    @base.ql_require(
      sample_number < max_samples,
      "max number of samples (" +
      max_samples.to_string() +
      ") reached, while error is still above tolerance (" +
      tolerance.to_string() +
      ")",
    )
    let error_max = (self.max_error)(error)
    let order = (self.max_error)(@montecarlo.McResult::scale(error, error_max)) /
      tolerance /
      tolerance
    let estimated = (sample_number.to_double() * order * 0.8 -
    sample_number.to_double()).to_int()
    let next_batch = @cmp.minimum(
      @cmp.maximum(estimated, min_samples),
      max_samples - sample_number,
    )
    sample_number += next_batch
    model.addSamples(next_batch)
    error = (self.error_estimate)(model.sampleAccumulator())
  }
  (self.mean)(model.sampleAccumulator())
}

///|
/// Simulates the requested total number of samples.
pub fn[PathType, ResultType : @montecarlo.McResult, Statistics] McSimulationBase::valueWithSamples(
  self : McSimulationBase[PathType, ResultType, Statistics],
  requested_samples : Int32,
) -> ResultType raise {
  let model = self.mc_model.unwrap()
  let sample_number = (self.samples)(model.sampleAccumulator())
  @base.ql_require(
    requested_samples >= sample_number,
    "number of already simulated samples (" +
    sample_number.to_string() +
    ") greater than requested samples (" +
    requested_samples.to_string() +
    ")",
  )
  model.addSamples(requested_samples - sample_number)
  (self.mean)(model.sampleAccumulator())
}

///|
/// Returns the error estimate from the accumulated samples.
pub fn[PathType, ResultType : @montecarlo.McResult, Statistics] McSimulationBase::errorEstimate(
  self : McSimulationBase[PathType, ResultType, Statistics],
) -> ResultType raise {
  (self.error_estimate)(self.mc_model.unwrap().sampleAccumulator())
}

///|
/// Returns the accumulated statistics.
pub fn[PathType, ResultType : @montecarlo.McResult, Statistics] McSimulationBase::sampleAccumulator(
  self : McSimulationBase[PathType, ResultType, Statistics],
) -> Statistics raise {
  self.mc_model.unwrap().sampleAccumulator()
}

///|
/// Builds the Monte Carlo model and performs the requested calculation.
pub fn[PathType, ResultType : @montecarlo.McResult, Statistics] McSimulationBase::calculate(
  self : McSimulationBase[PathType, ResultType, Statistics],
  required_tolerance : Double,
  required_samples : Int32,
  max_samples : Int32,
) -> Unit raise {
  let tolerance_is_set = !@base.is_null(required_tolerance)
  let samples_are_set = !@base.is_null(required_samples)
  @base.ql_require(
    tolerance_is_set || samples_are_set,
    "neither tolerance nor number of samples set",
  )
  let path_source = (self.path_source)()
  let path_pricer = (self.path_pricer)()
  let statistics = (self.new_statistics)()
  let model = if self.control_variate {
    let control_value = match self.control_value_provider {
      Some(provider) => Some(provider())
      None => self.control_value
    }
    @base.ql_require(
      control_value is Some(_),
      "engine does not provide control-variation price",
    )
    @base.ql_require(
      self.control_path_pricer is Some(_),
      "engine does not provide control-variation path pricer",
    )
    let control_path_source = self.control_path_source.map(generator => {
      generator()
    })
    @montecarlo.MonteCarloModel::new(
      path_source,
      path_pricer,
      statistics,
      self.accumulate,
      self.antithetic_variate,
      control_pricer=self.control_path_pricer.unwrap()(),
      control_option_value=control_value.unwrap(),
      control_path_source?,
    )
  } else {
    @montecarlo.MonteCarloModel::new(
      path_source,
      path_pricer,
      statistics,
      self.accumulate,
      self.antithetic_variate,
    )
  }
  self.mc_model = Some(model)
  if tolerance_is_set {
    if !@base.is_null(max_samples) {
      ignore(self.value(required_tolerance, max_samples~, min_samples=1023))
    } else {
      ignore(self.value(required_tolerance))
    }
  } else {
    ignore(self.valueWithSamples(required_samples))
  }
  ()
}
