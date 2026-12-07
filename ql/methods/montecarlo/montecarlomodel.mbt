// Ported from QuantLib v1.44 ql/methods/montecarlo/montecarlomodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2007 StatPro Italia srl

///|
/// Result operations required by MonteCarloModel, following the D0198 mapping.
pub(open) trait McResult {
  fn copy(Self) -> Self
  fn add(Self, Self) -> Self
  fn sub(Self, Self) -> Self
  fn scale(Self, Double) -> Self
}

///|
pub impl McResult for Double with fn copy(value) {
  value
}

///|
pub impl McResult for Double with fn add(left, right) {
  left + right
}

///|
pub impl McResult for Double with fn sub(left, right) {
  left - right
}

///|
pub impl McResult for Double with fn scale(value, factor) {
  value * factor
}

///|
pub impl McResult for @linear_algebra.QlArray with fn copy(value) {
  value.copy()
}

///|
pub impl McResult for @linear_algebra.QlArray with fn add(left, right) {
  left + right
}

///|
pub impl McResult for @linear_algebra.QlArray with fn sub(left, right) {
  left - right
}

///|
pub impl McResult for @linear_algebra.QlArray with fn scale(value, factor) {
  value.mul_scalar(factor)
}

///|
/// Adapts regular and antithetic path generation to a common source.
pub struct McPathSource[PathType] {
  next : () -> @randomnumbers.Sample[PathType] raise
  antithetic : () -> @randomnumbers.Sample[PathType] raise
}

///|
/// Creates a path source from regular and antithetic sampling callbacks.
pub fn[PathType] McPathSource::new(
  next~ : () -> @randomnumbers.Sample[PathType] raise,
  antithetic~ : () -> @randomnumbers.Sample[PathType] raise,
) -> McPathSource[PathType] {
  { next, antithetic, }
}

///|
/// Adapts a scalar path generator.
pub fn[Generator : MonteCarloSequenceGenerator] McPathSource::from_path_generator(
  generator : PathGenerator[Generator],
) -> McPathSource[Path] {
  McPathSource::new(next=() => generator.next(), antithetic=() => {
    generator.antithetic()
  })
}

///|
/// Adapts a multi-asset path generator.
pub fn[Generator : MonteCarloSequenceGenerator] McPathSource::from_multi_path_generator(
  generator : MultiPathGenerator[Generator],
) -> McPathSource[MultiPath] {
  McPathSource::new(next=() => generator.next(), antithetic=() => {
    generator.antithetic()
  })
}

///|
/// General-purpose Monte Carlo model for path samples, using the D0198 mapping.
pub struct MonteCarloModel[PathType, ResultType, Statistics] {
  priv path_source : McPathSource[PathType]
  priv path_pricer : (PathType) -> ResultType raise
  priv sample_accumulator : Statistics
  priv accumulate : (Statistics, ResultType, Double) -> Unit raise
  priv antithetic_variate : Bool
  priv control_pricer : ((PathType) -> ResultType raise)?
  priv control_option_value : ResultType?
  priv control_path_source : McPathSource[PathType]?
}

///|
/// Creates a model with injected statistics accumulation and optional control variates.
/// `None` for `control_option_value` disables control variates, matching the C++
/// default-constructed result value without assuming a zero value for every result type.
pub fn[PathType, ResultType : McResult, Statistics] MonteCarloModel::new(
  path_source : McPathSource[PathType],
  path_pricer : (PathType) -> ResultType raise,
  sample_accumulator : Statistics,
  accumulate : (Statistics, ResultType, Double) -> Unit raise,
  antithetic_variate : Bool,
  control_pricer? : (PathType) -> ResultType raise,
  control_option_value? : ResultType,
  control_path_source? : McPathSource[PathType],
) -> MonteCarloModel[PathType, ResultType, Statistics] {
  {
    path_source,
    path_pricer,
    sample_accumulator,
    accumulate,
    antithetic_variate,
    control_pricer,
    control_option_value: control_option_value.map(value => {
      McResult::copy(value)
    }),
    control_path_source,
  }
}

///|
/// Creates a scalar-result model with general statistics.
pub fn[PathType] MonteCarloModel::with_general_statistics(
  path_source : McPathSource[PathType],
  path_pricer : (PathType) -> Double raise,
  antithetic_variate : Bool,
  control_pricer? : (PathType) -> Double raise,
  control_option_value? : Double,
  control_path_source? : McPathSource[PathType],
) -> MonteCarloModel[PathType, Double, @statistics.GeneralStatistics] {
  MonteCarloModel::new(
    path_source,
    path_pricer,
    @statistics.GeneralStatistics::new(),
    fn(stats, value, weight) raise { stats.add(value, weight~) },
    antithetic_variate,
    control_pricer?,
    control_option_value?,
    control_path_source?,
  )
}

///|
/// Creates a scalar-result model with risk statistics.
pub fn[PathType] MonteCarloModel::with_statistics(
  path_source : McPathSource[PathType],
  path_pricer : (PathType) -> Double raise,
  antithetic_variate : Bool,
  control_pricer? : (PathType) -> Double raise,
  control_option_value? : Double,
  control_path_source? : McPathSource[PathType],
) -> MonteCarloModel[PathType, Double, @statistics.Statistics] {
  MonteCarloModel::new(
    path_source,
    path_pricer,
    @statistics.Statistics::new(),
    fn(stats, value, weight) raise { stats.add(value, weight~) },
    antithetic_variate,
    control_pricer?,
    control_option_value?,
    control_path_source?,
  )
}

///|
/// Creates an array-result model with sequence statistics.
pub fn[PathType] MonteCarloModel::with_sequence_statistics(
  path_source : McPathSource[PathType],
  path_pricer : (PathType) -> @linear_algebra.QlArray raise,
  antithetic_variate : Bool,
  control_pricer? : (PathType) -> @linear_algebra.QlArray raise,
  control_option_value? : @linear_algebra.QlArray,
  control_path_source? : McPathSource[PathType],
) -> MonteCarloModel[
  PathType,
  @linear_algebra.QlArray,
  @statistics.SequenceStatistics,
] raise @base.QlError {
  MonteCarloModel::new(
    path_source,
    path_pricer,
    @statistics.GenericSequenceStatistics::new(),
    fn(stats, value, weight) raise {
      @statistics.GenericSequenceStatistics::add_from_iter(
        stats,
        value.iter(),
        weight~,
      )
    },
    antithetic_variate,
    control_pricer?,
    control_option_value?,
    control_path_source?,
  )
}

///|
/// Adds the requested number of samples to the accumulator.
pub fn[PathType, ResultType : McResult, Statistics] MonteCarloModel::addSamples(
  self : MonteCarloModel[PathType, ResultType, Statistics],
  samples : Int32,
) -> Unit raise {
  for _ in 1..<=samples {
    let path = (self.path_source.next)()
    let mut price = McResult::copy((self.path_pricer)(path.value))
    match (self.control_pricer, self.control_option_value) {
      (Some(control_pricer), Some(option_value)) => {
        let control_path = match self.control_path_source {
          Some(source) => (source.next)()
          None => path
        }
        let control_value = McResult::copy(control_pricer(control_path.value))
        price = McResult::sub(McResult::add(price, option_value), control_value)
      }
      _ => ()
    }
    if self.antithetic_variate {
      let antithetic_path = (self.path_source.antithetic)()
      let mut antithetic_price = McResult::copy(
        (self.path_pricer)(antithetic_path.value),
      )
      match (self.control_pricer, self.control_option_value) {
        (Some(control_pricer), Some(option_value)) => {
          let control_path = match self.control_path_source {
            Some(source) => (source.antithetic)()
            None => antithetic_path
          }
          let control_value = McResult::copy(control_pricer(control_path.value))
          antithetic_price = McResult::sub(
            McResult::add(antithetic_price, option_value),
            control_value,
          )
        }
        _ => ()
      }
      (self.accumulate)(
        self.sample_accumulator,
        McResult::scale(McResult::add(price, antithetic_price), 0.5),
        path.weight,
      )
    } else {
      (self.accumulate)(self.sample_accumulator, price, path.weight)
    }
  }
}

///|
/// Returns the model's sample accumulator.
pub fn[PathType, ResultType : McResult, Statistics] MonteCarloModel::sampleAccumulator(
  self : MonteCarloModel[PathType, ResultType, Statistics],
) -> Statistics {
  self.sample_accumulator
}
