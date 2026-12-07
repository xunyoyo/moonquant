// Ported from QuantLib v1.44 ql/models/marketmodels/models/piecewiseconstantvariance.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/models/piecewiseconstantvariance.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Mark Joshi

///|
/// Piecewise constant variance data used by market models.
pub(open) trait PiecewiseConstantVariance {
  fn variances(Self) -> Array[Double]
  fn volatilities(Self) -> Array[Double]
  fn rate_times(Self) -> Array[Double]
  fn variance(Self, Int32) -> Double raise @base.QlError = _
  fn volatility(Self, Int32) -> Double raise @base.QlError = _
  fn total_variance(Self, Int32) -> Double raise @base.QlError = _
  fn total_volatility(Self, Int32) -> Double raise @base.QlError = _
}

///|
impl PiecewiseConstantVariance with fn variance(self, i) raise @base.QlError {
  let values = self.variances()
  @base.ql_require(i >= 0 && i < values.length(), "invalid step index")
  values[i]
}

///|
impl PiecewiseConstantVariance with fn volatility(self, i) raise @base.QlError {
  let values = self.volatilities()
  @base.ql_require(i >= 0 && i < values.length(), "invalid step index")
  values[i]
}

///|
impl PiecewiseConstantVariance with fn total_variance(self, i) raise @base.QlError {
  let values = self.variances()
  @base.ql_require(i >= 0 && i < values.length(), "invalid step index")
  for step = 0, total = 0.0; step <= i; {
    continue step + 1, total + values[step]
  } nobreak {
    total
  }
}

///|
impl PiecewiseConstantVariance with fn total_volatility(self, i) raise @base.QlError {
  let total = self.total_variance(i)
  let times = self.rate_times()
  (total / times[i]).sqrt()
}
