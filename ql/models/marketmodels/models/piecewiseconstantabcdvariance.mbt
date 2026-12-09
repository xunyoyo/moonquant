// Ported from QuantLib v1.44 ql/models/marketmodels/models/piecewiseconstantabcdvariance.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/models/piecewiseconstantabcdvariance.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Mark Joshi

///|
/// Piecewise constant rate variance derived from an ABCD volatility function.
pub struct PiecewiseConstantAbcdVariance {
  priv variances_ : Array[Double]
  priv volatilities_ : Array[Double]
  priv rate_times_ : Array[Double]
  priv coefficients : (Double, Double, Double, Double)
}

///|
pub fn PiecewiseConstantAbcdVariance::new(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  reset_index : Int32,
  rate_times : Array[Double],
) -> Self raise @base.QlError {
  @marketmodels.checkIncreasingTimes(rate_times)
  @base.ql_require(
    rate_times.length() > 1,
    "Rate times must contain at least two values",
  )
  @base.ql_require(
    reset_index >= 0 && reset_index < rate_times.length() - 1,
    "resetIndex ({reset_index}) must be less than rateTimes.size()-1 ({rate_times.length() - 1})",
  )
  let abcd = @parametric.AbcdFunction::new(a~, b~, c~, d~)
  let variances = Array::make(rate_times.length() - 1, 0.0)
  let volatilities = Array::make(rate_times.length() - 1, 0.0)
  for i in 0..<=reset_index {
    let start_time = if i == 0 { 0.0 } else { rate_times[i - 1] }
    let variance = abcd.variance(
      start_time,
      rate_times[i],
      rate_times[reset_index],
    )
    let total_time = rate_times[i] - start_time
    variances[i] = variance
    volatilities[i] = (variance / total_time).sqrt()
  }
  {
    variances_: variances,
    volatilities_: volatilities,
    rate_times_: rate_times.copy(),
    coefficients: (a, b, c, d),
  }
}

///|
pub fn PiecewiseConstantAbcdVariance::variances(self : Self) -> Array[Double] {
  // Return a snapshot of the C++ const-reference data, per K0033.
  self.variances_.copy()
}

///|
pub fn PiecewiseConstantAbcdVariance::volatilities(
  self : Self,
) -> Array[Double] {
  // Return a snapshot of the C++ const-reference data, per K0033.
  self.volatilities_.copy()
}

///|
pub fn PiecewiseConstantAbcdVariance::rate_times(self : Self) -> Array[Double] {
  // Return a snapshot of the C++ const-reference data, per K0033.
  self.rate_times_.copy()
}

///|
pub fn PiecewiseConstantAbcdVariance::getABCD(
  self : Self,
) -> (Double, Double, Double, Double) {
  self.coefficients
}

///|
pub impl PiecewiseConstantVariance for PiecewiseConstantAbcdVariance with fn variances(
  self,
) {
  PiecewiseConstantAbcdVariance::variances(self)
}

///|
pub impl PiecewiseConstantVariance for PiecewiseConstantAbcdVariance with fn volatilities(
  self,
) {
  PiecewiseConstantAbcdVariance::volatilities(self)
}

///|
pub impl PiecewiseConstantVariance for PiecewiseConstantAbcdVariance with fn rate_times(
  self,
) {
  PiecewiseConstantAbcdVariance::rate_times(self)
}
