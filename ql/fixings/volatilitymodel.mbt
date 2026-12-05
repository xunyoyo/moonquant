// Ported from QuantLib v1.44 ql/volatilitymodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Joseph Wang

///|
/// Estimates local volatility from a series of quote observations.
/// The callback carries the C++ class template parameter as a MoonBit type parameter.
pub struct LocalVolatilityEstimator[T] {
  calculate_ : (TimeSeries[T]) -> TimeSeries[Double] raise
}

///|
pub fn[T] LocalVolatilityEstimator::new(
  calculate : (TimeSeries[T]) -> TimeSeries[Double] raise,
) -> LocalVolatilityEstimator[T] {
  { calculate_: calculate, }
}

///|
pub fn[T] LocalVolatilityEstimator::calculate(
  self : LocalVolatilityEstimator[T],
  quotes : TimeSeries[T],
) -> TimeSeries[Double] raise {
  copy_real_time_series((self.calculate_)(quotes))
}

///|
fn copy_real_time_series(series : TimeSeries[Double]) -> TimeSeries[Double] {
  let copy = TimeSeries::new()
  for (date, value) in series.iter() {
    copy.set(date, value)
  }
  copy
}

///|
/// Transforms and calibrates a volatility time series.
pub(open) trait VolatilityCompositor {
  fn calculate(Self, volatility_series : TimeSeries[Double]) -> TimeSeries[
    Double,
  ] raise
  fn calibrate(Self, volatility_series : TimeSeries[Double]) -> Unit raise
}
