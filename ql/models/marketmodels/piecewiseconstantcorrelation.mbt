// Ported from QuantLib v1.44 ql/models/marketmodels/piecewiseconstantcorrelation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Mark Joshi

///|
pub(open) trait PiecewiseConstantCorrelation {
  fn times(Self) -> Array[Double]
  fn rate_times(Self) -> Array[Double]
  fn correlations(Self) -> Array[@linear_algebra.Matrix]
  fn number_of_rates(Self) -> Int32
  fn correlation(Self, Int32) -> @linear_algebra.Matrix raise @base.QlError = _
}

///|
impl PiecewiseConstantCorrelation with fn correlation(self, i) raise @base.QlError {
  let values = self.correlations()
  @base.ql_require(
    i >= 0 && i < values.length(),
    "index (\{i}) must be less than correlations vector size (\{values.length()})",
  )
  // C++ returns a const reference. Return a copy so callers cannot mutate state, per K0033.
  values[i].copy()
}
