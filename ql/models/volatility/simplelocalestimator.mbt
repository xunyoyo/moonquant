// Ported from QuantLib v1.44 ql/models/volatility/simplelocalestimator.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Joseph Wang

///|
/// Estimates annualized local volatility from consecutive quote observations.
pub struct SimpleLocalEstimator {
  year_fraction_ : Double
}

///|
pub fn SimpleLocalEstimator::new(
  year_fraction : Double,
) -> SimpleLocalEstimator {
  { year_fraction_: year_fraction, }
}

///|
pub fn SimpleLocalEstimator::calculate(
  self : SimpleLocalEstimator,
  quote_series : @fixings.TimeSeries[Double],
) -> @fixings.TimeSeries[Double] {
  let values = quote_series.values()
  let dates = quote_series.dates()
  let result = @fixings.TimeSeries::new()
  for i in 1..<values.length() {
    result.set(
      dates[i],
      @core_math.ln(values[i] / values[i - 1]).abs() /
      self.year_fraction_.sqrt(),
    )
  }
  result
}
