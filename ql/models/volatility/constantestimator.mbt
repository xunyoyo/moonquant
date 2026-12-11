// Ported from QuantLib v1.44 ql/models/volatility/constantestimator.hpp.
// Ported from QuantLib v1.44 ql/models/volatility/constantestimator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Joseph Wang

///|
/// Constant-estimator volatility model with annualized volatilities.
pub struct ConstantEstimator {
  size_ : Int32
}

///|
pub fn ConstantEstimator::new(size : Int32) -> ConstantEstimator {
  { size_: size, }
}

///|
pub fn ConstantEstimator::calculate(
  self : ConstantEstimator,
  volatility_series : @fixings.TimeSeries[Double],
) -> @fixings.TimeSeries[Double] {
  let values = volatility_series.values()
  let dates = volatility_series.dates()
  let result = @fixings.TimeSeries::new()
  let mut i = self.size_
  while i < values.length() {
    let mut sum = 0.0
    let mut sum_squared = 0.0
    let mut j = i - self.size_
    while j < i {
      let value = values[j]
      sum += value
      sum_squared += value * value
      j += 1
    }
    let size = self.size_.to_double()
    let estimate = (sum_squared / size - sum * sum / size / (size + 1.0)).sqrt()
    result.set(dates[i], estimate)
    i += 1
  }
  result
}

///|
pub fn ConstantEstimator::calibrate(
  _self : ConstantEstimator,
  _volatility_series : @fixings.TimeSeries[Double],
) -> Unit {
  ()
}

///|
pub impl @fixings.VolatilityCompositor for ConstantEstimator with fn calculate(
  self,
  volatility_series,
) {
  self.calculate(volatility_series)
}

///|
pub impl @fixings.VolatilityCompositor for ConstantEstimator with fn calibrate(
  self,
  volatility_series,
) {
  self.calibrate(volatility_series)
}
