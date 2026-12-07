// Ported from QuantLib v1.44 ql/models/marketmodels/models/volatilityinterpolationspecifier.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Mark Joshi

///|
/// Specifies volatility data for synthetic rates interleaved with market rates.
pub(open) trait VolatilityInterpolationSpecifier {
  fn set_scaling_factors(Self, Array[Double]) -> Unit
  fn set_last_caplet_vol(Self, Double) -> Unit
  fn interpolated_variances(Self) -> Array[&PiecewiseConstantVariance]
  fn original_variances(Self) -> Array[&PiecewiseConstantVariance]
  fn get_period(Self) -> Int32
  fn get_offset(Self) -> Int32
  fn get_no_big_rates(Self) -> Int32
  fn get_no_small_rates(Self) -> Int32
}
